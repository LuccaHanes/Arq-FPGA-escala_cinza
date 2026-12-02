module hdmi_tx (
    input  logic       clk_pixel,   // 25.2 MHz
    input  logic       clk_serial,  // 126 MHz (5x clk_pixel)
    input  logic       rst_n,
    input  logic [7:0] r,
    input  logic [7:0] g,
    input  logic [7:0] b,
    input  logic       hsync,
    input  logic       vsync,
    input  logic       de,          // Data Enable (1 na área visível 640x480)
    output logic       tmds_clk_p,
    output logic       tmds_clk_n,
    output logic [2:0] tmds_d_p,
    output logic [2:0] tmds_d_n
);

    logic [9:0] tmds_r, tmds_g, tmds_b;

    // Codificadores TMDS 8b/10b para os 3 canais (Canal 0 leva HSync e VSync)
    tmds_encoder enc_b (.clk(clk_pixel), .rst_n(rst_n), .din(b), .ctrl({vsync, hsync}), .de(de), .dout(tmds_b));
    tmds_encoder enc_g (.clk(clk_pixel), .rst_n(rst_n), .din(g), .ctrl(2'b00),          .de(de), .dout(tmds_g));
    tmds_encoder enc_r (.clk(clk_pixel), .rst_n(rst_n), .din(r), .ctrl(2'b00),          .de(de), .dout(tmds_r));

    logic [9:0] canais [0:2];
    assign canais[0] = tmds_b;
    assign canais[1] = tmds_g;
    assign canais[2] = tmds_r;

    logic [2:0] serial_data;
    logic       serial_clk;

    // Serializadores DDR 10:1 nativos da Gowin (transmitem 10 bits por ciclo de pixel)
    genvar i;
    generate
        for (i = 0; i < 3; i++) begin : gen_ser
            OSER10 #(
                .GSREN("false"),
                .LSREN("true")
            ) u_oser (
                .Q(serial_data[i]),
                .D0(canais[i][0]), .D1(canais[i][1]), .D2(canais[i][2]), .D3(canais[i][3]), .D4(canais[i][4]),
                .D5(canais[i][5]), .D6(canais[i][6]), .D7(canais[i][7]), .D8(canais[i][8]), .D9(canais[i][9]),
                .PCLK(clk_pixel),
                .FCLK(clk_serial),
                .RESET(~rst_n)
            );

            ELVDS_OBUF u_obuf (
                .I(serial_data[i]),
                .O(tmds_d_p[i]),
                .OB(tmds_d_n[i])
            );
        end
    endgenerate

    // Canal de Clock TMDS (padrão fixo 10'b00000_11111 reproduz o clock de 25.2 MHz)
    OSER10 #(
        .GSREN("false"),
        .LSREN("true")
    ) u_oser_clk (
        .Q(serial_clk),
        .D0(1'b1), .D1(1'b1), .D2(1'b1), .D3(1'b1), .D4(1'b1),
        .D5(1'b0), .D6(1'b0), .D7(1'b0), .D8(1'b0), .D9(1'b0),
        .PCLK(clk_pixel),
        .FCLK(clk_serial),
        .RESET(~rst_n)
    );

    ELVDS_OBUF u_obuf_clk (
        .I(serial_clk),
        .O(tmds_clk_p),
        .OB(tmds_clk_n)
    );

endmodule

// Submódulo Codificador TMDS padrão DVI 1.0
module tmds_encoder (
    input  logic       clk,
    input  logic       rst_n,
    input  logic [7:0] din,
    input  logic [1:0] ctrl,
    input  logic       de,
    output logic [9:0] dout
);
    logic [3:0] n1_din;
    logic [8:0] q_m;
    logic [3:0] n1_qm, n0_qm;
    logic signed [4:0] dc_bias;

    assign n1_din = din[0] + din[1] + din[2] + din[3] + din[4] + din[5] + din[6] + din[7];

    always_comb begin
        if (n1_din > 4'd4 || (n1_din == 4'd4 && din[0] == 1'b0)) begin
            q_m[0] = din[0];
            for (int k = 1; k < 8; k++) q_m[k] = ~(q_m[k-1] ^ din[k]);
            q_m[8] = 1'b0;
        end else begin
            q_m[0] = din[0];
            for (int k = 1; k < 8; k++) q_m[k] = q_m[k-1] ^ din[k];
            q_m[8] = 1'b1;
        end
    end

    assign n1_qm = q_m[0] + q_m[1] + q_m[2] + q_m[3] + q_m[4] + q_m[5] + q_m[6] + q_m[7];
    assign n0_qm = 4'd8 - n1_qm;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dout    <= 10'b1101010100;
            dc_bias <= '0;
        end else if (!de) begin
            dc_bias <= '0;
            case (ctrl)
                2'b00: dout <= 10'b1101010100;
                2'b01: dout <= 10'b0010101011;
                2'b10: dout <= 10'b0101010100;
                2'b11: dout <= 10'b1010101011;
            endcase
        end else begin
            if (dc_bias == 0 || n1_qm == n0_qm) begin
                dout[9]   <= ~q_m[8];
                dout[8]   <= q_m[8];
                dout[7:0] <= q_m[8] ? q_m[7:0] : ~q_m[7:0];
                if (q_m[8] == 1'b0)
                    dc_bias <= dc_bias + signed'({1'b0, n0_qm}) - signed'({1'b0, n1_qm});
                else
                    dc_bias <= dc_bias + signed'({1'b0, n1_qm}) - signed'({1'b0, n0_qm});
            end else if ((dc_bias > 0 && n1_qm > n0_qm) || (dc_bias < 0 && n0_qm > n1_qm)) begin
                dout[9]   <= 1'b1;
                dout[8]   <= q_m[8];
                dout[7:0] <= ~q_m[7:0];
                dc_bias   <= dc_bias + (q_m[8] ? 5'sd2 : 5'sd0) + signed'({1'b0, n0_qm}) - signed'({1'b0, n1_qm});
            end else begin
                dout[9]   <= 1'b0;
                dout[8]   <= q_m[8];
                dout[7:0] <= q_m[7:0];
                dc_bias   <= dc_bias - (q_m[8] ? 5'sd0 : 5'sd2) + signed'({1'b0, n1_qm}) - signed'({1'b0, n0_qm});
            end
        end
    end
endmodule