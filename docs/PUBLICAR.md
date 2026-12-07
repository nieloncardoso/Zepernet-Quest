# Publicar o Zepernet Quest

O jogo está com as **oito fases** prontas: floresta, caverna, deserto, cristal,
castelo, pântano, masmorra e o trono do chefe. Cada fase tem controle do herói,
placar de moedas, porta dourada, game over e reinício com `R`; cinco fases têm
inimigos e a última tem o **chefe** (seis pisões na cabeça para vencer).

O build para navegador já está em `docs/` e é o que o GitHub Pages publica. O
projeto usa o renderer **Compatibility** e exporta **sem threads**, para
funcionar em hospedagem estática comum (o GitHub Pages não envia os cabeçalhos
de isolamento que o modo com threads exige).

## Jogar

<https://nieloncardoso.github.io/Zepernet-Quest/>

## 1. Ativar o GitHub Pages (uma vez)

1. Abra <https://github.com/nieloncardoso/Zepernet-Quest/settings/pages>.
2. Em **Build and deployment → Source**, escolha **Deploy from a branch**.
3. Em **Branch**, escolha **main** e a pasta **/docs**. Salve.
4. Espere 1–2 minutos. O link acima passa a funcionar.

O arquivo `docs/.nojekyll` desliga o Jekyll e garante que o `.wasm` e o `.pck`
sejam servidos como estão.

## 2. Regerar o build web

Os templates de exportação 4.7.2 já estão instalados. Pelo editor:

1. **Projeto → Exportar**.
2. Selecione o preset **Web**.
3. **Exportar Projeto** para `docs/index.html`.

Ou pelo terminal, na raiz do projeto:

```bash
godot --headless --path . --export-release "Web" "docs/index.html"
```

## 3. Testar localmente

Não abra o `index.html` com dois cliques (o navegador bloqueia o carregamento
dos arquivos). Suba um servidor na pasta:

```bash
cd docs
python -m http.server 8000
```

Depois abra `http://localhost:8000`.

## 4. itch.io (opcional)

1. Crie um projeto em <https://itch.io/game/new>.
2. Em **Kind of project**, escolha **HTML**.
3. Compacte **o conteúdo** de `docs/` em um `.zip` (o `index.html` precisa
   ficar na raiz do zip).
4. Em **Uploads**, envie o `.zip` e marque **This file will be played in the
   browser**.
5. Em **Embed options**, use `1280 × 720` e marque **Fullscreen button**.

## 5. Checklist do critério mínimo

- [x] Oito fases completas, da primeira ao trono do chefe
- [x] Controle do herói (andar e pular)
- [x] Placar de moedas na tela (`Moedas: x / y`)
- [x] Inimigos em cinco fases, com pisão e dano lateral
- [x] Game over ao cair no buraco, ficar sem corações ou encostar no chefe
- [x] Reinício com `R`, sem intervenção de quem desenvolveu
- [x] Chefe final com seis pontos de vida
- [x] Build web gerado em `docs/`
- [ ] GitHub Pages ativado (passo 1)
