# Devil Addons Suite — WoW: Forever

Coleção de addons Lua feitos sob medida para **World of Warcraft: Forever** (`1.60.1` / `Interface: 16001`).

## Projetos

| Projeto | Tipo | Descrição | Comando |
|---|---|---|---|
| **DevilHUD** | Addon Lua | HUD de Druida com temas *Wildshape*, slots dinâmicos (`6–30` por linha), aba `General` no Spellbook e suporte a **skills/buffs/debuffs/HoTs/itens customizados**. | `/devilhud` ou `/dhud` |
| **DevilAura** | Addon Lua | Auras de escudo curvas e barras verticais (`Side bars`, `Arcs`, `Ice arc`, `Crystal`, `Progress bar` + 19 estilos), movimento independente por buff e suporte a qualquer classe. | `/da` |

## Instalação dos Addons

Copie a pasta do addon desejado para:

```text
<Pasta do WoW Forever>\_forever_\Interface\AddOns\
```

Exemplo:
- `Interface\AddOns\DevilHUD\DevilHUD.toc`
- `Interface\AddOns\DevilAura\DevilAura.toc`

Depois rode `/reload` dentro do jogo.

## Compatibilidade

- **Cliente:** WoW: Forever `1.60.1` (`## Interface: 16001`)
- **APIs utilizadas:** `C_UnitAuras`, `C_Spell`, `C_SpellBook` (compatível com as restrições modernas do cliente)

## Estrutura de Commits

Este repositório segue o padrão **Conventional Commits**:
- `feat(...)` — novas funcionalidades
- `fix(...)` — correções de bug
- `perf(...)` — melhorias de desempenho
- `docs(...)` — documentação
- `chore(...)` — manutenção / configuração do repositório
