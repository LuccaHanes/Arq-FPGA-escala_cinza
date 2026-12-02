module rgb2gray (
    input  logic [7:0] r,
    input  logic [7:0] g,
    input  logic [7:0] b,
    output logic [7:0] gray
);

    // 16 bits comportam até 65.535 (máximo da soma é 256 * 255 = 65.280)
    logic [15:0] soma;

    always_comb begin
        soma = (16'd77 * r) + (16'd150 * g) + (16'd29 * b);
        gray = soma[15:8]; // Equivalente a (soma >> 8)
    end

endmodule