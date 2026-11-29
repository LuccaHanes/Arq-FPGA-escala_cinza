import os
import sys
from PIL import Image

# Garante que o Python encontre o convert_img.py mesmo se você rodar o script a partir da raiz
PASTA_SOFTWARE = os.path.dirname(os.path.abspath(__file__))
if PASTA_SOFTWARE not in sys.path:
    sys.path.insert(0, PASTA_SOFTWARE)

from convert_img import LARGURA, ALTURA

RAIZ_PROJETO = os.path.dirname(PASTA_SOFTWARE)
PASTA_DATA = os.path.join(RAIZ_PROJETO, "data")
TOTAL_PIXELS = LARGURA * ALTURA

def carregar_hex_pixels(caminho_arquivo):
    if not os.path.exists(caminho_arquivo):
        raise FileNotFoundError(f"Arquivo não encontrado: '{caminho_arquivo}'")

    pixels = []
    with open(caminho_arquivo, "r") as f:
        for num_linha, linha in enumerate(f, start=1):
            dado = linha.strip()
            # Ignora linhas vazias ou comentários de simuladores Verilog (//)
            if not dado or dado.startswith("//"):
                continue
            # Sinaliza caso o Verilog tenha gerado estados indefinidos (xx ou zz)
            if "x" in dado.lower() or "z" in dado.lower():
                raise ValueError(f"Valor indefinido ('{dado}') na linha {num_linha} de '{caminho_arquivo}'.")
            pixels.append(int(dado, 16))
    return pixels

def reconstruir_imagem(pixels, caminho_saida):
    img = Image.new("L", (LARGURA, ALTURA))
    buf = img.load()
    for idx, valor in enumerate(pixels[:TOTAL_PIXELS]):
        y = idx // LARGURA
        x = idx % LARGURA
        buf[x, y] = valor
    img.save(caminho_saida)

def validar(arq_gabarito, arq_simulacao, arq_img_saida):
    gabarito = carregar_hex_pixels(arq_gabarito)
    simulacao = carregar_hex_pixels(arq_simulacao)

    print(f"Pixels no gabarito : {len(gabarito)}")
    print(f"Pixels na simulação: {len(simulacao)}")

    if len(simulacao) != TOTAL_PIXELS:
        print(f"[AVISO] Esperado {TOTAL_PIXELS} pixels, mas a simulação gerou {len(simulacao)}.")

    limite = min(len(gabarito), len(simulacao))
    erros = []

    for i in range(limite):
        if gabarito[i] != simulacao[i]:
            y = i // LARGURA
            x = i % LARGURA
            erros.append((i, x, y, gabarito[i], simulacao[i]))

    if len(simulacao) >= TOTAL_PIXELS:
        reconstruir_imagem(simulacao, arq_img_saida)
        print(f"Imagem reconstruída salva em: {arq_img_saida}")

    if not erros and len(simulacao) == TOTAL_PIXELS:
        print("\n[SUCESSO] 100% dos 16.384 pixels coincidem exatamente com o gabarito!")
    else:
        print(f"\n[FALHA] Foram encontrados {len(erros)} pixels divergentes.")
        for idx, x, y, esp, obt in erros[:10]:
            print(f"  - Pixel {idx} (x={x}, y={y}): Esperado {esp:02X} ({esp}), Obtido {obt:02X} ({obt})")
        if len(erros) > 10:
            print(f"  ... e mais {len(erros) - 10} diferenças.")

def main():
    arq_gabarito = os.path.join(PASTA_DATA, "gabarito_out.txt")

    # Permite passar um arquivo customizado via terminal (ex: --teste para validar o próprio gabarito)
    if len(sys.argv) > 1 and sys.argv[1] == "--teste":
        arq_simulacao = arq_gabarito
        print("Executando auto-teste usando o próprio gabarito...")
    else:
        arq_simulacao = os.path.join(PASTA_DATA, "simulacao_out.txt")

    arq_img_saida = os.path.join(PASTA_DATA, "resultado_fpga.png")
    validar(arq_gabarito, arq_simulacao, arq_img_saida)

if __name__ == "__main__":
    main()