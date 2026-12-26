# Devil Addons Suite — WoW: Forever

Coleção de addons Lua feitos sob medida para **World of Warcraft: Forever** (`1.60.1` / `Interface: 16001`).

## Projetos

| Projeto | Tipo | Descrição | Comando |
|---|---|---|---|
| **DevilHUD** | Addon Lua | HUD de Druida (`v2.6.0-devil`) com temas *Wildshape*, até `30` slots sem buracos, reordenação drag-and-drop no Edit Mode, aba `General` no Spellbook e **skills/buffs/debuffs/HoTs/itens customizados**. | `/devilhud` ou `/dhud` |
| **DevilAura** | Addon Lua | Auras de escudo curvas e barras verticais (`v1.4.2`, 24 estilos), rastreio `Player`/`Target`/`Focus`, filtro `mineOnly` e memória segura em combate (`issecretvalue`). | `/da` |
| **DevilBagValue** | Addon Lua | Valor da **Bag**, **Banco** e **Tudo** (`v1.2.0`) separado por personagem, com abas **`AH` / `Vendor` / `DE` / `Melhor`** via `Auctionator.API.v1`, checkboxes por item e acoplamento automático na bag. | `/dbv` |
| **DevilLootToast** | Addon Lua | Feed de loot com cards minimalistas e fade nativo (`v1.0.1`, zero `OnUpdate`), barra de raridade, pool reutilizável e preços **Vendor / AH / DE / Melhor** via `Auctionator`. | `/dlt` |

## Instalação dos Addons

Copie a pasta do addon desejado para:

```text
<Pasta do WoW Forever>\_forever_\Interface\AddOns\
```

Exemplo:
- `Interface\AddOns\DevilHUD\DevilHUD.toc`
- `Interface\AddOns\DevilAura\DevilAura.toc`
- `Interface\AddOns\DevilBagValue\DevilBagValue.toc`
- `Interface\AddOns\DevilLootToast\DevilLootToast.toc`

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
