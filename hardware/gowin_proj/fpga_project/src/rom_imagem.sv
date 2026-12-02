module rom_imagem (
    input  logic        clk,
    input  logic [13:0] addr,
    output logic [23:0] pixel_rgb
);

    // Declaração explícita de array unpacked (16.384 palavras de 24 bits)
    logic [23:0] memoria [0:16383];

    initial begin
        $readmemh("../../../data/imagem_in.hex", memoria);
    end

    always_ff @(posedge clk) begin
        pixel_rgb <= memoria[addr];
    end

endmodule