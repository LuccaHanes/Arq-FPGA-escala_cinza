module top (
    input  logic       clk_27m,
    input  logic       rst_n,
    output logic       tmds_clk_p,
    output logic       tmds_clk_n,
    output logic [2:0] tmds_d_p,
    output logic [2:0] tmds_d_n
);

    // 1. Geração de Clocks: 27 MHz -> 126 MHz (Serial) e 25.2 MHz (Pixel)
    logic clk_serial;
    logic clk_pixel;
    logic pll_lock;
    logic sys_rst_n;

    rPLL #(
        .FCLKIN("27"),
        .IDIV_SEL(2),     // Divide por 3 -> 9 MHz
        .FBDIV_SEL(13),   // Multiplica por 14 -> 126 MHz
        .ODIV_SEL(4)
    ) u_pll (
        .CLKOUT(clk_serial),
        .LOCK(pll_lock),
        .CLKIN(clk_27m),
        .RESET(~rst_n),
        .RESET_P(1'b0),
        .CLKFB(1'b0),
        .FBDSEL(6'b0),
        .IDSEL(6'b0),
        .ODSEL(6'b0),
        .PSDA(4'b0),
        .DUTYDA(4'b0),
        .FDLY(4'b0)
    );

    CLKDIV #(
        .DIV_MODE("5"),
        .GSREN("false")
    ) u_clkdiv (
        .CLKOUT(clk_pixel),
        .HCLKIN(clk_serial),
        .RESETN(pll_lock),
        .CALIB(1'b1)
    );

    assign sys_rst_n = rst_n & pll_lock;

    // 2. Contadores de Sincronismo VGA 640x480 @ 60 Hz (800 x 525 totais)
    logic [9:0] h_cnt;
    logic [9:0] v_cnt;

    always_ff @(posedge clk_pixel or negedge sys_rst_n) begin
        if (!sys_rst_n) begin
            h_cnt <= 10'd0;
            v_cnt <= 10'd0;
        end else begin
            if (h_cnt == 10'd799) begin
                h_cnt <= 10'd0;
                if (v_cnt == 10'd524)
                    v_cnt <= 10'd0;
                else
                    v_cnt <= v_cnt + 10'd1;
            end else begin
                h_cnt <= h_cnt + 10'd1;
            end
        end
    end

    logic hsync, vsync, de;
    assign hsync = ~((h_cnt >= 10'd656) && (h_cnt < 10'd752));
    assign vsync = ~((v_cnt >= 10'd490) && (v_cnt < 10'd492));
    assign de    = (h_cnt < 10'd640) && (v_cnt < 10'd480);

    // 3. Janela Centralizada 256x256 (Zoom 2x da imagem 128x128)
    // X: 192..447 | Y: 112..367
    // Antecipa h_cnt em 1 ciclo (h_prox) para compensar a latência de 1 clock da BSRAM
    logic [9:0] h_prox;
    assign h_prox = (h_cnt == 10'd799) ? 10'd0 : (h_cnt + 10'd1);

    logic dentro_imagem;
    assign dentro_imagem = (h_cnt >= 10'd192) && (h_cnt < 10'd448) &&
                           (v_cnt >= 10'd112) && (v_cnt < 10'd368);

    logic [6:0] img_x, img_y;
    logic [13:0] addr_rom;

    always_comb begin
        if ((h_prox >= 10'd192) && (h_prox < 10'd448) &&
            (v_cnt  >= 10'd112) && (v_cnt  < 10'd368)) begin
            img_x = (h_prox - 10'd192) >> 1; // Divide por 2 -> 0..127
            img_y = (v_cnt  - 10'd112) >> 1; // Divide por 2 -> 0..127
        end else begin
            img_x = 7'd0;
            img_y = 7'd0;
        end
        addr_rom = {img_y, img_x}; // Equivalente a y * 128 + x
    end

    // 4. Núcleo do Projeto: ROM RGB -> Conversor Escala de Cinza
    logic [23:0] rgb_rom;
    logic [7:0]  gray_pixel;

  rom_imagem u_rom (
    .clk(clk_pixel),
    .addr(addr_rom),
    .pixel_rgb(rgb_rom)
);

    rgb2gray u_conversor (
        .r(rgb_rom[23:16]),
        .g(rgb_rom[15:8]),
        .b(rgb_rom[7:0]),
        .gray(gray_pixel)
    );

    // 5. Saída de Vídeo (Cinza dentro da janela, azul escuro no fundo da tela)
    logic [7:0] vga_r, vga_g, vga_b;

    always_comb begin
        if (dentro_imagem) begin
            vga_r = gray_pixel;
            vga_g = gray_pixel;
            vga_b = gray_pixel;
        end else begin
            vga_r = 8'd20;
            vga_g = 8'd30;
            vga_b = 8'd55;
        end
    end

    // 6. Transmissor HDMI
    hdmi_tx u_hdmi (
        .clk_pixel(clk_pixel),
        .clk_serial(clk_serial),
        .rst_n(sys_rst_n),
        .r(vga_r),
        .g(vga_g),
        .b(vga_b),
        .hsync(hsync),
        .vsync(vsync),
        .de(de),
        .tmds_clk_p(tmds_clk_p),
        .tmds_clk_n(tmds_clk_n),
        .tmds_d_p(tmds_d_p),
        .tmds_d_n(tmds_d_n)
    );

endmodule