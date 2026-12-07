# Zepernet Quest

Jogo 2D de plataforma em **Godot 4.7**, escrito em **GDScript**, com tema
**medieval**: um cavaleiro precisa atravessar **8 fases**, cada uma com cenário
próprio, pegar as moedas e derrotar o **Senhor das Trevas**. O cavaleiro, as
moedas, os cenários, o chefe, os sons e as músicas são feitos por código — o
projeto não depende de imagens ou áudios externos.

Objetivo: pegar as moedas de cada fase, chegar ao **portão dourado** e, na última
fase, derrotar o **Senhor das Trevas** com seis pisões na cabeça. O herói tem
**três corações**: encostar em um inimigo (ou no chefe) custa um coração, com
empurrão e um instante de invulnerabilidade. Cair no buraco é **game over** —
`R` reinicia a fase.

![Fase do jogo](docs/screenshot.png)

**Jogue no navegador:** <https://nieloncardoso.github.io/Zepernet-Quest/>

## Menu de entrada

![Menu de entrada](docs/screenshot-menu.png)

O jogo abre num menu desenhado por código, com castelo, lua e lanternas. As
opções são **Jogar**, **Som: ligado/desligado** e **Como jogar** — use `↑` `↓`
(ou `W` `S`) e `Enter`/`Espaço`, ou o mouse. `Esc` volta ao menu a qualquer
momento, inclusive no meio de uma fase.

## As oito fases

| # | Fase | Moedas | Cenário | Inimigos |
|---|---|---|---|---|
| 1 | Floresta Sombria | 6 | árvores, vaga-lumes e castelo ao longe | — |
| 2 | Cavernas Ecoantes | 7 | teto de pedra, estalactites e cogumelos brilhantes | 2 goblins e 1 morcego |
| 3 | Ruínas do Deserto | 7 | dunas, colunas quebradas e arco em ruínas | 2 escorpiões e 1 esqueleto |
| 4 | Bosque de Cristal | 7 | cristais gigantes, aurora e brilhos | — |
| 5 | Castelo Sombrio | 8 | salão com janelas em arco, colunas e bandeiras | 2 esqueletos e 1 morcego |
| 6 | Pântano Nebuloso | 7 | árvores tortas, névoa, poças e vaga-lumes | 2 slimes e 1 morcego |
| 7 | Masmorra do Castelo | 7 | celas com grades, correntes, ossos e tochas | 2 ratos e 1 esqueleto |
| 8 | Trono do Senhor das Trevas | 4 | sala do trono com lua de sangue e braseiros | o chefe |

## Inimigos

![Inimigos nas ruínas do deserto](docs/screenshot-enemies.png)

Cinco fases têm bichos que patrulham um trecho do chão ou de uma plataforma:

- **Cavernas Ecoantes** — goblins de clava e um morcego;
- **Ruínas do Deserto** — escorpiões e um esqueleto de espada;
- **Castelo Sombrio** — esqueletos e um morcego;
- **Pântano Nebuloso** — slimes e um morcego;
- **Masmorra do Castelo** — ratos e um esqueleto.

Pule em cima da cabeça para derrotá-los e dar um quique. Encostar de lado custa
um coração; sem corações, é game over. Os morcegos voam em zigue-zague e também
podem ser pisados.

Na última fase o portão fica **trancado com grades** até o chefe cair. A luta
tem **seis golpes** e **três fases**: ele começa investindo, passa a dar saltos
que soltam **ondas de choque** pelo chão e, no fim, fica mais rápido e dispara
**três bolas de fogo**. Só o pisão na cabeça tira vida; encostar de lado machuca
o herói.

![Chefe final](docs/screenshot-boss.png)

## Como jogar

| Tecla | Ação |
|---|---|
| `A` / `←` | andar para a esquerda |
| `D` / `→` | andar para a direita |
| `Espaço` / `W` / `↑` | pular (segurar = pulo mais alto) |
| `Espaço` na cabeça do inimigo | derrotar o inimigo |
| `R` | reiniciar a fase |
| `M` | ligar/desligar o som |
| `Esc` | voltar ao menu |
| `1`–`8` | ir direto para uma fase (atalho) |

## Como executar

1. Instale o [Godot 4.7](https://godotengine.org/download).
2. Abra o `project.godot` pelo gerenciador de projetos.
3. Aperte `F5`.

## Tecnologias

- Godot 4.7 (renderer Compatibility, roda no navegador)
- GDScript
- `CharacterBody2D` para a física do personagem (`move_and_slide`)
- `Area2D` para a coleta das moedas, a porta e o chefe
- `StaticBody2D` + `RectangleShape2D` para o chão e as plataformas
- Dados das fases em `levels.gd` (o mesmo `main.gd` monta as oito)
- Chefe com 6 pontos de vida, três fases e ataques telegrafados (investida, salto e bolas de fogo)
- Inimigos por fase com patrulha, morcegos voadores e pisão que os derrota
- Herói com três corações e invulnerabilidade temporária na luta final
- Efeitos e músicas sintetizados em WAV por `tools/gen_audio.py` e tocados por um autoload
- Visual medieval desenhado com `_draw()`: cavaleiro, castelo, tijolos, tochas e portão
- Um cenário diferente por fase: floresta, caverna, deserto, cristais, salão, pântano, masmorra e sala do trono
- Texturas de chão por tema (grama, rocha, areia, cristal, madeira e pedra)
- Salvamento em JSON com `FileAccess`

## Estrutura

```
audio/         WAVs gerados por tools/gen_audio.py (efeitos e músicas)
scenes/
  menu.tscn    menu de entrada (título, opções e fundo)
  main.tscn    fase atual (o script monta o cenário)
  player.tscn  personagem (CharacterBody2D + colisão)
  coin.tscn    moeda (Area2D + colisão circular)
  boss.tscn    chefe da última fase (Area2D)
  enemy.tscn   inimigos de fase (goblin, escorpião, esqueleto, slime, rato e morcego)
scripts/
  game.gd      autoload: recordes, salvamento, teclas e progresso da partida
  audio.gd     autoload: efeitos, músicas em loop e tecla M
  menu.gd      menu desenhado por código, navegação por teclado e mouse
  levels.gd    dados das 8 fases (cenário, plataformas, moedas, chefe)
  main.gd      monta a fase, HUD, vitória, game over e passagem de fase
  player.gd    movimento, pulo com coyote time, dano e queda no buraco
  boss.gd      três fases, investida, salto, bolas de fogo e derrota
  enemy.gd     patrulha, morcego voador e pisão que derrota o inimigo
  orb.gd       bola de fogo do chefe
  shockwave.gd onda de choque do salto
  burst.gd     explosão curta dos golpes e da queda do chefe
  coin.gd      animação e coleta
  brick.gd     tijolos de pedra do chão e das plataformas
  door.gd      portão com tochas, grades e estado trancado/aberto
tools/
  gen_audio.py sintetiza todos os sons e músicas (Python, sem download)
```

## Progresso salvo

Ao terminar as oito fases, o jogo grava `user://save.json` com o total de
moedas (53) e o tempo somado da partida:

```json
{
  "best_score": 53,
  "best_time": 186.4,
  "runs": 3,
  "last_played": "2026-12-07"
}
```

No Windows, o arquivo fica em `%APPDATA%\Godot\app_userdata\Zepernet Quest\save.json`.

## O que pratiquei

- Física de plataforma: gravidade, pulo com altura variável, *coyote time* e *jump buffer*
- Menu de entrada com navegação por teclado e mouse, recorde e tela de instruções
- Estado de jogo: vitória, game over, reinício e passagem de fase
- Dados de fase em uma estrutura única, reaproveitada pelas oito fases
- Chefe com máquina de estados: patrulha, pré-aviso, investida, salto, tiro e recuperação
- Síntese de áudio: ondas quadradas, triângulo e ruído gerando efeitos e músicas em loop
- Identidade visual medieval: cavaleiro com elmo, escudo e espada; castelo com bandeiras; portão com tochas e grades
- Separação entre estado global (autoload) e lógica da fase
- Criação de nós por código e desenho com `_draw()`
- Persistência simples em JSON
- Construção de HUD com `CanvasLayer` e `Label`
