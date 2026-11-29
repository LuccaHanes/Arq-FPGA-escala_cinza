import os
import shutil
from PIL import Image

RAIZ_PROJETO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PASTA_IMAGENS = os.path.join(RAIZ_PROJETO, "imagens")
PASTA_DATA = os.path.join(RAIZ_PROJETO, "data")

EXTENSOES_VALIDAS = (".png", ".jpg", ".jpeg", ".bmp")
LARGURA = 128
ALTURA = 128

def escolher_imagem():
    if not os.path.exists(PASTA_IMAGENS):
        raise FileNotFoundError(f"A pasta '{PASTA_IMAGENS}' não existe.")

    imagens = [
        arq for arq in sorted(os.listdir(PASTA_IMAGENS))
        if arq.lower().endswith(EXTENSOES_VALIDAS)
    ]

    if not imagens:
        raise FileNotFoundError(f"Nenhuma imagem encontrada em '{PASTA_IMAGENS}'.")

    print("\nImagens disponíveis na pasta 'images/':")
    for idx, nome in enumerate(imagens, start=1):
        print(f"  [{idx}] {nome}")

    while True:
        escolha = input("\nDigite o número da imagem que deseja converter: ").strip()
        if escolha.isdigit():
            indice = int(escolha) - 1
            if 0 <= indice < len(imagens):
                return os.path.join(PASTA_IMAGENS, imagens[indice])
        print(f"Opção inválida. Digite um número entre 1 e {len(imagens)}.")

def processar_imagem(caminho_img):
    nome_arquivo = os.path.basename(caminho_img)
    nome_base, _ = os.path.splitext(nome_arquivo)

    # Cria uma subpasta exclusiva para esta imagem dentro de data/ (ex: data/teste/)
    pasta_saida_img = os.path.join(PASTA_DATA, nome_base)
    os.makedirs(pasta_saida_img, exist_ok=True)

    arq_hex_individual = os.path.join(pasta_saida_img, f"{nome_base}_in.hex")
    arq_gab_individual = os.path.join(pasta_saida_img, f"{nome_base}_gabarito.txt")
    arq_preview = os.path.join(pasta_saida_img, f"{nome_base}_convertida.png")

    img_redim = Image.open(caminho_img).convert("RGB").resize((LARGURA, ALTURA))
    img_preview = Image.new("L", (LARGURA, ALTURA))
    pixels_preview = img_preview.load()

    with open(arq_hex_individual, "w") as f_in, open(arq_gab_individual, "w") as f_out:
        for y in range(ALTURA):
            for x in range(LARGURA):
                r, g, b = img_redim.getpixel((x, y))
                gray = (77 * r + 150 * g + 29 * b) >> 8

                f_in.write(f"{r:02X}{g:02X}{b:02X}\n")
                f_out.write(f"{gray:02X}\n")
                pixels_preview[x, y] = gray

    img_preview.save(arq_preview)

    # Copia para a raiz de data/ para manter os arquivos ativos da FPGA atualizados
    shutil.copyfile(arq_hex_individual, os.path.join(PASTA_DATA, "imagem_in.hex"))
    shutil.copyfile(arq_gab_individual, os.path.join(PASTA_DATA, "gabarito_out.txt"))

    print(f"\n[OK] '{nome_arquivo}' convertida com sucesso!")
    print(f" -> Pasta gerada: data/{nome_base}/")
    print(" -> Arquivos ativos na raiz de data/ (imagem_in.hex e gabarito_out.txt) atualizados.")

def main():
    os.makedirs(PASTA_DATA, exist_ok=True)
    caminho_escolhido = escolher_imagem()
    processar_imagem(caminho_escolhido)

if __name__ == "__main__":
    main()