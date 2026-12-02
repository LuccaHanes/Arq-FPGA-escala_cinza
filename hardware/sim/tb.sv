`timescale 1ns / 1ps

module tb;

    localparam int PROFUNDIDADE = 16384;
    localparam int LARGURA_ADDR = 14;
    // Clock nativo da Tang Nano 9K: 27 MHz (período ~ 37.04 ns)
    localparam real PERIODO_CLK = 37.037;

    logic                    clk;
    logic                    rst_n;
    logic                    enable;
    logic [LARGURA_ADDR-1:0] addr_atual;
    logic [7:0]              gray_out;
    logic                    pixel_valid;
    logic                    fim_quadro;

    int arquivo_saida;
    int pixels_gravados;

    // Instância do módulo principal (DUT)
    top #(
        .PROFUNDIDADE(PROFUNDIDADE),
        .LARGURA_ADDR(LARGURA_ADDR),
        .ARQUIVO_HEX("imagem_in.hex")
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .enable(enable),
        .addr_atual(addr_atual),
        .gray_out(gray_out),
        .pixel_valid(pixel_valid),
        .fim_quadro(fim_quadro)
    );

    // Geração de clock 27 MHz
    initial clk = 1'b0;
    always #(PERIODO_CLK / 2.0) clk = ~clk;

    // Captura de saída para validação em Python
    always @(posedge clk) begin
        if (rst_n && pixel_valid) begin
            $fdisplay(arquivo_saida, "%02X", gray_out);
            pixels_gravados++;
        end
    end

    // Estímulos principais
    initial begin
        // Configuração de dump de ondas para visualização (GTKWave / RTL Bench)
        $dumpfile("ondas.vcd");
        $dumpvars(0, tb);

        arquivo_saida = $fopen("simulacao_out.txt", "w");
        if (arquivo_saida == 0) begin
            $display("[ERRO] Nao foi possivel criar simulacao_out.txt");
            $finish;
        end

        pixels_gravados = 0;
        rst_n  = 1'b0;
        enable = 1'b0;

        // Mantém reset por 5 ciclos de clock
        repeat (5) @(posedge clk);
        rst_n = 1'b1;

        // Inicia o processamento dos 16.384 pixels
        @(posedge clk);
        enable = 1'b1;

        // Aguarda o sinal de fim do quadro
        wait (fim_quadro == 1'b1);
        // Aguarda mais 2 ciclos para drenar o último pixel da latência da ROM
        repeat (2) @(posedge clk);
        enable = 1'b0;

        $fclose(arquivo_saida);

        $display("==================================================");
        $display("[SIMULACAO CONCLUIDA]");
        $display("Total de pixels processados e salvos: %0d", pixels_gravados);
        if (pixels_gravados == PROFUNDIDADE)
            $display("Status: OK (16.384 pixels gerados em simulacao_out.txt)");
        else
            $display("Status: AVISO (Esperado %0d, obtido %0d)", PROFUNDIDADE, pixels_gravados);
        $display("==================================================");

        $finish;
    end

endmodule