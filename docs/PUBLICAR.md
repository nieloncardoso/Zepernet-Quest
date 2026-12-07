# Publicar o Zepernet Quest

O jogo já está pronto para o **nível mínimo viável**: uma fase completa, com
controle do herói, placar de moedas, vitória na porta dourada, game over ao cair
no buraco e reinício com `R`.

Falta só gerar o arquivo que roda no navegador e subir em um link público.

## 1. Exportar para Web (Godot)

1. Abra o projeto no Godot 4.7.
2. Menu **Editor → Gerenciar Modelos de Exportação** (Manage Export Templates).
   Se ainda não estiverem instalados, clique em **Baixar e Instalar** (é um
   download único de ~1 GB; serve para todas as exportações).
3. Menu **Projeto → Exportar**.
4. Clique em **Adicionar… → Web**.
5. Em **Export Path**, escolha `build/web/index.html`.
6. Clique em **Exportar Projeto**. O Godot cria a pasta `build/web/` com
   `index.html`, `.wasm`, `.pck` e os arquivos de suporte.

## 2. Testar localmente

Não abra o `index.html` com dois cliques (o navegador bloqueia o carregamento
dos arquivos). Suba um servidor na pasta:

```bash
cd build/web
python -m http.server 8000
```

Depois abra `http://localhost:8000`.

## 3. Publicar no itch.io

1. Crie um projeto em <https://itch.io/game/new>.
2. Em **Kind of project**, escolha **HTML**.
3. Compacte **o conteúdo** de `build/web/` em um `.zip` (o `index.html` precisa
   ficar na raiz do zip, não dentro de uma subpasta).
4. Em **Uploads**, envie o `.zip` e marque **This file will be played in the
   browser**.
5. Em **Embed options**, use `1280 × 720` e marque **Fullscreen button**.
6. Salve e use o link público (`https://SEU-USUARIO.itch.io/zepernet-quest`).

> Se o jogo ficar em tela preta no itch.io, verifique se o upload foi feito com
> o conteúdo da pasta `build/web` na raiz do zip e se o projeto está marcado
> como HTML (não como "Downloadable").

## 4. Alternativa: GitHub Pages

O mesmo `build/web/` pode ser publicado no próprio repositório:

1. Copie o conteúdo para `docs/`.
2. No GitHub: **Settings → Pages → Deploy from a branch → main / docs**.
3. O link fica `https://nieloncardoso.github.io/Zepernet-Quest/`.

## 5. Checklist do critério mínimo

- [x] Uma fase completa, do início à porta dourada
- [x] Controle do herói (andar e pular)
- [x] Placar de moedas na tela (`Moedas: x / 6`)
- [x] Game over ao cair no buraco
- [x] Reinício com `R`, sem intervenção de quem desenvolveu
- [ ] Build web gerado
- [ ] Link público no itch.io (ou GitHub Pages)
