# Zepernet Quest

Jogo 2D de plataforma em **Godot 4.7**, escrito em **GDScript**. O personagem, as moedas e o cenário são desenhados por código — o projeto não depende de imagens externas.

Objetivo: pegar as **6 moedas** e chegar à **porta dourada**. Se cair no buraco, é **game over** — `R` reinicia a fase.

![Fase do jogo](docs/screenshot.png)

**Jogue no navegador:** <https://nieloncardoso.github.io/Zepernet-Quest/>

## Como jogar

| Tecla | Ação |
|---|---|
| `A` / `←` | andar para a esquerda |
| `D` / `→` | andar para a direita |
| `Espaço` / `W` / `↑` | pular (segurar = pulo mais alto) |
| `R` | reiniciar a fase |

## Como executar

1. Instale o [Godot 4.7](https://godotengine.org/download).
2. Abra o `project.godot` pelo gerenciador de projetos.
3. Aperte `F5`.

## Tecnologias

- Godot 4.7 (renderer Compatibility, roda no navegador)
- GDScript
- `CharacterBody2D` para a física do personagem (`move_and_slide`)
- `Area2D` para a coleta das moedas e a porta
- `StaticBody2D` + `RectangleShape2D` para o chão e as plataformas
- Salvamento em JSON com `FileAccess`

## Estrutura

```
scenes/
  main.tscn    fase única (nó raiz com o script da fase)
  player.tscn  personagem (CharacterBody2D + colisão)
  coin.tscn    moeda (Area2D + colisão circular)
scripts/
  game.gd      autoload: recordes, salvamento e teclas
  main.gd      monta cenário, moedas, HUD, vitória e game over
  player.gd    movimento, pulo com coyote time e queda no buraco
  coin.gd      animação e coleta
```

## Progresso salvo

Ao terminar a fase, o jogo grava `user://save.json`:

```json
{
  "best_score": 6,
  "best_time": 14.2,
  "runs": 3,
  "last_played": "2026-12-02"
}
```

No Windows, o arquivo fica em `%APPDATA%\Godot\app_userdata\Zepernet Quest\save.json`.

## O que pratiquei

- Física de plataforma: gravidade, pulo com altura variável, *coyote time* e *jump buffer*
- Estado de jogo: vitória, game over e reinício sem recarregar o programa
- Separação entre estado global (autoload) e lógica da fase
- Criação de nós por código e desenho com `_draw()`
- Persistência simples em JSON
- Construção de HUD com `CanvasLayer` e `Label`
