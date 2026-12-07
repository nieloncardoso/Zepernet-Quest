# Zepernet Quest

Jogo 2D de plataforma em **Godot 4.7**, escrito em **GDScript**, com tema
**medieval**: um cavaleiro precisa atravessar **6 fases**, cada uma com cenário
próprio, pegar as moedas e derrotar o **Senhor das Trevas**. O cavaleiro, as
moedas, os cenários e o chefe são desenhados por código — o projeto não depende
de imagens externas.

Objetivo: pegar as moedas de cada fase, chegar ao **portão dourado** e, na última
fase, derrotar o **Senhor das Trevas** com três pisões na cabeça. Se cair no
buraco (ou encostar no chefe pelo lado), é **game over** — `R` reinicia a fase.

![Fase do jogo](docs/screenshot.png)

**Jogue no navegador:** <https://nieloncardoso.github.io/Zepernet-Quest/>

## As seis fases

| # | Fase | Moedas | Cenário |
|---|---|---|---|
| 1 | Floresta Sombria | 6 | árvores, vaga-lumes e castelo ao longe |
| 2 | Cavernas Ecoantes | 7 | teto de pedra, estalactites e cogumelos brilhantes |
| 3 | Ruínas do Deserto | 7 | dunas, colunas quebradas e arco em ruínas |
| 4 | Bosque de Cristal | 7 | cristais gigantes, aurora e brilhos |
| 5 | Castelo Sombrio | 8 | salão com janelas em arco, colunas e bandeiras |
| 6 | Trono do Senhor das Trevas | 4 | sala do trono com lua de sangue e braseiros |

Na última fase o portão fica **trancado com grades** até o chefe cair; cada
pisão na cabeça dele tira uma vida, e ele fica mais rápido a cada golpe.

![Chefe final](docs/screenshot-boss.png)

## Como jogar

| Tecla | Ação |
|---|---|
| `A` / `←` | andar para a esquerda |
| `D` / `→` | andar para a direita |
| `Espaço` / `W` / `↑` | pular (segurar = pulo mais alto) |
| `R` | reiniciar a fase |
| `1`–`6` | ir direto para uma fase (atalho) |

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
- Dados das fases em `levels.gd` (o mesmo `main.gd` monta as seis)
- Chefe com vida, invulnerabilidade temporária e ataque por salto
- Visual medieval desenhado com `_draw()`: cavaleiro, castelo, tijolos, tochas e portão
- Um cenário diferente por fase: floresta, caverna, deserto, cristais, salão e sala do trono
- Texturas de chão por tema (grama, rocha, areia, cristal, madeira e pedra)
- Salvamento em JSON com `FileAccess`

## Estrutura

```
scenes/
  main.tscn    fase atual (o script monta o cenário)
  player.tscn  personagem (CharacterBody2D + colisão)
  coin.tscn    moeda (Area2D + colisão circular)
  boss.tscn    chefe da última fase (Area2D)
scripts/
  game.gd      autoload: recordes, salvamento, teclas e progresso da partida
  levels.gd    dados das 6 fases (cenário, plataformas, moedas, chefe)
  main.gd      monta a fase, HUD, vitória, game over e passagem de fase
  player.gd    movimento, pulo com coyote time e queda no buraco
  boss.gd      patrulha, vida e derrota do chefe
  coin.gd      animação e coleta
  brick.gd     tijolos de pedra do chão e das plataformas
  door.gd      portão com tochas, grades e estado trancado/aberto
```

## Progresso salvo

Ao terminar as seis fases, o jogo grava `user://save.json` com o total de
moedas (39) e o tempo somado da partida:

```json
{
  "best_score": 39,
  "best_time": 186.4,
  "runs": 3,
  "last_played": "2026-12-07"
}
```

No Windows, o arquivo fica em `%APPDATA%\Godot\app_userdata\Zepernet Quest\save.json`.

## O que pratiquei

- Física de plataforma: gravidade, pulo com altura variável, *coyote time* e *jump buffer*
- Estado de jogo: vitória, game over, reinício e passagem de fase
- Dados de fase em uma estrutura única, reaproveitada pelas seis fases
- Chefe com vida, invulnerabilidade temporária e ataque por salto
- Identidade visual medieval: cavaleiro com elmo, escudo e espada; castelo com bandeiras; portão com tochas e grades
- Separação entre estado global (autoload) e lógica da fase
- Criação de nós por código e desenho com `_draw()`
- Persistência simples em JSON
- Construção de HUD com `CanvasLayer` e `Label`
