# God's Wrath — Guia completo para montar o cenário do jogo

> Escrito em 09/12/2026 para o Carlos montar o cemitério sozinho na cena do jogo (`Cenarios/Mapa/mapa_jogo.tscn`).
> Tudo aqui foi testado no projeto. Os prints estão em `Docs/guia/img/` (abra este arquivo no VS Code com
> **Ctrl+Shift+V** para ver as imagens). O editor está em português; os nomes dos menus seguem a sua tela.

---

## Sumário

1. [O mapa que já está pronto](#1-o-mapa-que-já-está-pronto)
2. [O editor em 5 minutos (navegar, selecionar, atalhos)](#2-o-editor-em-5-minutos)
3. [Lista de todos os assets e onde estão](#3-lista-de-assets)
4. [Colocar objetos na cena (instanciar, duplicar, encostar no chão)](#4-colocar-objetos-na-cena)
5. [Mover, girar e redimensionar](#5-mover-girar-e-redimensionar)
6. [Texturas de chão: grama e cobblestone (como "duplicar" e repetir)](#6-texturas-de-chão-grama-e-cobblestone)
7. [Preencher o terreno rápido (espalhadores, fileiras, floresta)](#7-preencher-o-terreno-rápido)
8. [Cercas e portões (inclusive os que só abrem por um lado)](#8-cercas-e-portões)
9. [Altar da Madona (checkpoint)](#9-altar-da-madona-checkpoint)
10. [Inimigos: colocar, duplicar e configurar](#10-inimigos)
11. [NavMesh: como funciona aqui e como resolver problemas](#11-navmesh)
12. [Player, iluminação da noite e a lua](#12-player-iluminação-e-lua)
13. [Otimização e boas práticas](#13-otimização-e-boas-práticas)
14. [Problemas comuns (FAQ)](#14-problemas-comuns-faq)
15. [Checklist antes de entregar](#15-checklist-antes-de-entregar)

---

## 1. O mapa que já está pronto

Abra `Cenarios/Mapa/mapa_jogo.tscn` (aba **Arquivos**, duplo clique) e rode com **F6** (roda a cena aberta).

| Região | Onde fica (coordenadas do Godot) | O que tem |
|---|---|---|
| **Cemitério** (para você montar) | plano, altura 0, X de −60 a +60, Z de +40 a −40 | só grama. O nó vazio **`Cemiterio`** existe para você pôr tudo dentro dele |
| **Escadaria** | começa em Z −40 (chão) e chega em Z −80 (altura 18), 2 lances de 30 degraus com patamar no meio | muretas, pilares, rampa invisível de colisão |
| **Encosta** | dos dois lados da escadaria | 150 cruzes espalhadas (nó `Colina/CruzesDaEncosta`) |
| **Platô / arena do chefe** | altura 18, centro em (0, 18, −110), plano | 12.000 lírios (nó `Colina/LiriosDaArena`), marcador **`SpawnChefe`** |
| **Igreja** (só cenário) | (0, 18, −142), porta virada para a arena | lua alinhada atrás da torre vista do topo da escada |
| **Floresta falsa** | em volta de tudo | 700 carvalhos + arbustos, parede invisível, fundo escuro |
| **Player** | (0, 0.5, 30), no sul do cemitério | — |

Lembre: no Godot **−Z é o norte** (para "frente" do mapa, a escadaria) e **+Y é para cima**.

![Topo da escada: lua atrás da torre](img/jogo_topo_escada.png)
*Vista do topo da escadaria: arena de lírios e a igreja alinhada com a lua de sangue.*

![Escadaria vista de cima](img/jogo_escadaria.png)
*A escadaria cercada de cruzes, com a mata fechando o horizonte.*

![Cemitério vazio](img/jogo_cemiterio_vazio.png)
*A área do cemitério, vazia, esperando você.*

> **Não mexa** nos nós `Terreno`, `ChaoFora`, `Navegacao` e `Colina` (a não ser que queira mudar a colina). Dica:
> selecione-os e clique no **cadeado** da barra de ferramentas da viewport (ou Ctrl+L) para não arrastá-los sem querer.

---

## 2. O editor em 5 minutos

![Editor com a floresta selecionada](img/editor_floresta_falsa.png)
*Esquerda em cima: **Cena** (árvore de nós). Esquerda embaixo: **Arquivos**. Centro: **viewport 3D**. Direita: **Inspetor**
(propriedades do nó selecionado). Embaixo: **Saída** (mensagens e erros).*

### Navegar na viewport 3D
| Ação | Como |
|---|---|
| Olhar em volta / voar | **segure o botão direito** do mouse e use **W A S D** (Q/E descem/sobem); a rodinha com o botão direito apertado muda a velocidade |
| Orbitar | botão do meio (rodinha) apertado e arrastar |
| Andar de lado | Shift + botão do meio |
| Zoom | rodinha |
| **Focar no objeto selecionado** | **F** (quando você se perder, selecione algo na árvore e aperte F) |
| Vistas fixas | teclado numérico: 7 = de cima, 1 = frente, 3 = lado; 5 alterna perspectiva/ortogonal |

### Ferramentas (barra acima da viewport)
| Tecla | Ferramenta |
|---|---|
| **Q** | selecionar |
| **W** | mover (setas vermelha X, verde Y, azul Z) |
| **E** | girar |
| **R** | escalar (redimensionar) |
| **T** | alterna eixos **locais** (do objeto) e **globais** (do mundo) |

### Atalhos que você vai usar o tempo todo
| Atalho | O que faz |
|---|---|
| **Ctrl+S** | salvar a cena (salve muito!) |
| **Ctrl+Z / Ctrl+Y** | desfazer / refazer |
| **Ctrl+D** | duplicar o nó selecionado (com tudo dentro) |
| **Del** | apagar o nó |
| **F6** | rodar a cena aberta · **F8** parar |
| **PgDn** (Page Down) | **encostar o objeto no chão** (ver 4.3) |
| Ctrl + arrastar o gizmo | mover/girar com encaixe (snap) |

---

## 3. Lista de assets

Todos os modelos já vêm **com colisão e material** (é só arrastar). Tamanhos aproximados em metros (L × P × A).

### Cemitério — cenas prontas (`Cenarios/Cemiterio/`)
| Arquivo | Tamanho | Observação |
|---|---|---|
| `Mausoleu.tscn` | 4,6 × 6,2 × 6 | dá para subir a escada até a porta |
| `AltarMadona.tscn` | 1,7 × 1,7 × 4,1 | **checkpoint** (acende com E) — ver seção 9 |
| `CercaSegmento.tscn` | 2 m de comprimento, 1,86 alto | começa na origem e vai para +X; encaixa uma na outra |
| `PortaoDuplo.tscn` | 2,8 m de vão | abre por um lado só — ver seção 8 |
| `PortaoSimples.tscn` | 1,1 m de vão | idem |

### Props (`Cenarios/Cemiterio/modelos/props/`, arquivos `.glb`)
| Arquivo | Tamanho | Colisão |
|---|---|---|
| `lapide_grande.glb` | 1,9 × 1,25 × 2,0 | sim |
| `lapide_media.glb` | 0,95 × 0,6 × 1,25 | sim |
| `lapide_pequena.glb` | 0,85 × 0,6 × 1,1 | sim |
| `rocha_grande / media / pequena / mini.glb` | 1,5 / 0,9 / 0,45 / 0,28 | sim |
| `rochedo.glb` | 3,5 × 1,8 × 1,6 | sim |
| `arvore_grande / media / fina.glb` | 7,5 / 5,2 / 4,6 de altura | só o tronco |
| `carvalho_a / b / c / d.glb` | 8,5–10 de altura, copa 7–9 de largura | só o tronco |
| `ruina_parede.glb` | 3,4 × 0,75 × 3,3 | sim (a janela é vazada) |
| `entulho.glb` | 2,6 × 1,8 × 0,8 | sim |
| `coluna.glb` / `coluna_caida.glb` | 0,6 × 0,6 × 2,0 / 1,6 deitada | sim |
| `capim_seco.glb`, `espinhos_a/b/c.glb` | 0,3–0,7 | não (atravessa) |
| `monte_terra.glb`, `monte_folhas.glb`, `ossos.glb` | 0,5–2 | não |

### Colina (`Cenarios/Colina/modelos/`)
| Arquivo | Observação |
|---|---|
| `cruzes.glb` | 3 cruzes (A, B, C) num arquivo só — melhor usar com o espalhador (seção 7) |
| `lirios.glb` | 3 lírios — usar com o espalhador |
| `igreja.glb` | **sem colisão** no arquivo; a do mapa tem caixas adicionadas à mão |

### Materiais (`Cenarios/Cemiterio/materiais/`)
`ps1_grama`, `ps1_cobblestone`, `ps1_pedra_mausoleu`, `ps1_pedra_musgo`, `ps1_ferro`, `ps1_folhagem`, `ps1_casca` etc.
Todos usam o shader PS1 (`Shaders/ps1.gdshader`).

---

## 4. Colocar objetos na cena

### 4.1 Arrastar da aba Arquivos
1. Na aba **Cena**, clique no nó **`Cemiterio`** (assim o objeto novo fica organizado dentro dele).
2. Na aba **Arquivos**, ache o asset (ex.: `Cenarios/Cemiterio/modelos/props/lapide_media.glb`).
3. **Arraste o arquivo para dentro da viewport 3D**, no ponto do chão onde quer o objeto. Ele cai exatamente onde o
   mouse aponta, em cima da superfície.
   - Alternativa: arraste o arquivo **para cima do nó `Cemiterio` na árvore** — ele entra na posição (0,0,0) e você
     move depois.
4. O nó novo aparece com o nome do arquivo. **Renomeie** (duplo clique no nome, ou F2) para algo útil: `LapideM_01`.

![Prop selecionado](img/editor_prop_selecionado.png)
*Uma lápide selecionada: o gizmo aparece na viewport e o Inspetor mostra Transform (posição, rotação, escala).*

> **Instância, não cópia:** o que você arrasta é uma *instância* do arquivo. Se um dia o modelo for melhorado e
> reexportado, **todas** as lápides do mapa atualizam sozinhas. Por isso **não** use "Tornar Local" nem edite o
> modelo por dentro da cena.

### 4.2 Duplicar
- Selecione o objeto e aperte **Ctrl+D**. A cópia nasce **no mesmo lugar** (por cima do original) — arraste-a com W.
- Dá para selecionar vários (Ctrl+clique na árvore, ou arrastar uma caixa na viewport com Q) e duplicar todos juntos.
- Duplicar inimigos, portões, altares: funciona igual (cada cópia é independente).

### 4.3 Encostar no chão (muito importante)
Objetos flutuando ou enterrados denunciam o cenário. Para colar um objeto no chão:
1. Selecione-o.
2. Aperte **PgDn** (Page Down) — ou menu **Transformar → Encaixar Objeto no Chão** (na barra da viewport).

Ele desce até tocar a primeira colisão abaixo. Funciona com vários selecionados ao mesmo tempo.

### 4.4 Organizar a árvore
Crie nós vazios para agrupar (botão **+** da aba Cena → `Node3D`), dentro de `Cemiterio`: `Lapides`, `Arvores`,
`Cercas`, `Inimigos`, `Decoracao`... Arraste os nós para dentro deles. Mover o grupo move tudo junto, e esconder
(o **olho** ao lado do nó) esconde tudo junto — ótimo para trabalhar por partes.

---

## 5. Mover, girar e redimensionar

### 5.1 Pelo gizmo (rápido)
- **W** e arraste uma seta (só naquele eixo) ou o quadradinho entre duas setas (num plano). Arrastar o centro move
  livre na tela.
- **E** e arraste um anel para girar. **Para variar objetos repetidos, gire só no anel verde (eixo Y)** — lápides e
  árvores todas iguais e alinhadas ficam artificiais.
- **R** e arraste: escala.
- Segure **Ctrl** enquanto arrasta para encaixar em passos (snap). Os passos ficam em **Transformar → Configurar
  Snap** (sugestão: mover 0,5 m, girar 15°, escala 10%).

### 5.2 Pelo Inspetor (preciso)
Selecione o objeto → Inspetor → seção **Transform** (abra a setinha "Node3D → Transform"):
- **Position**: posição em metros.
- **Rotation**: graus por eixo. Use quase sempre só o **Y**.
- **Scale**: escala por eixo. Clique na **corrente** ao lado para travar os três juntos.

### 5.3 Regras para redimensionar sem dor de cabeça
1. **Use escala uniforme** (X = Y = Z). Escala diferente por eixo deixa a colisão errada e o Godot avisa com um
   triângulo amarelo. Para variar tamanho, use algo entre **0,8 e 1,3**.
2. Prefira **cenas com tamanho certo** a escalas grandes: uma lápide em escala 3 vira um "monumento" com textura
   esticada (os pixels ficam 3× maiores que o resto).
3. A **textura escala junto** com o objeto. Para objetos de chão (planos de grama/cobblestone) não use Scale: mude o
   **tamanho do PlaneMesh** (ver seção 6).
4. Não escale o **Player** nem os **inimigos** (as animações, a velocidade e o alcance dos ataques foram medidos no
   tamanho atual). Se quiser um inimigo maior, me peça na próxima sessão.

---

## 6. Texturas de chão: grama e cobblestone

O chão do mapa (`Terreno`) já é todo de grama. O que você vai fazer é **pôr trilhas e pátios de cobblestone por cima**
(ou remendos de grama em outros lugares). A ideia é sempre: um **plano** (PlaneMesh) com um **material** que repete a
textura.

### 6.1 Entendendo o `escala_uv` (o "quantas vezes repete")
O plano tem a textura esticada **uma vez** nele inteiro. O shader PS1 tem o parâmetro **`escala_uv`**, que diz quantas
vezes a textura repete em cada direção:

```
escala_uv.x = largura do plano (m) ÷ metros por repetição
escala_uv.y = comprimento do plano (m) ÷ metros por repetição
```

Bons valores de "metros por repetição": **grama 3 m**, **cobblestone 3 m** (pedras de ~25 cm). Exemplo: trilha de
**3 × 40 m** → `escala_uv = (1, 13.3)`. Pátio de **12 × 12 m** → `(4, 4)`.

![Material da grama no Inspetor](img/editor_grama.png)
*O chão da vitrine selecionado: em "Surface Material Override" está o material com o shader PS1 e o `escala_uv`.*

### 6.2 Passo a passo: criar uma trilha de cobblestone
1. Selecione o nó `Cemiterio` → botão **+** → procure **`MeshInstance3D`** → Criar. Renomeie para `Trilha_01`.
2. No Inspetor, em **Mesh**, clique em `<vazio>` → **Novo PlaneMesh**.
3. Clique no PlaneMesh (para abrir as propriedades dele):
   - **Size**: ex. `x = 3`, `y = 20` (largura × comprimento em metros).
   - **Subdivide Width** e **Subdivide Depth**: **um a menos que o tamanho em metros** (para 3 × 20 → 2 e 19).
     ⚠️ Sem isso, o chão **treme** ("terremoto"): o efeito PS1 deforma polígonos grandes. Regra: **células de ~1 m**.
4. Desça até **Surface Material Override → 0** → clique em `<vazio>` → **Carregar** → escolha
   `Cenarios/Cemiterio/materiais/ps1_cobblestone.tres`.
5. **Torne o material único** (senão mudar a repetição muda em todas as trilhas): clique com o botão direito no
   material → **Tornar Único** (ou a setinha → "Make Unique").
6. Clique no material → **Shader Parameters** → **Escala Uv**: `x = 3 ÷ 3 = 1`, `y = 20 ÷ 3 = 6.67`.
7. Posição: **Y = 0.02** (2 cm acima do chão; em 0 ele "briga" com a grama e pisca — z-fighting). Gire no Y para
   apontar a trilha. Para curvas, use vários pedaços retos que se sobrepõem um pouco nas pontas.
8. **Não precisa de colisão**: o Player e os inimigos pisam no `Terreno` que está 2 cm abaixo.

### 6.3 "Duplicar a textura" — três jeitos, do mais simples ao mais organizado
1. **Ctrl+D numa trilha pronta** e mude o Size e o `escala_uv` da cópia. *Atenção:* depois do Ctrl+D a cópia
   **compartilha** o PlaneMesh e o material com o original — clique com o botão direito em cada um → **Tornar Único**
   antes de mudar.
2. **Salvar uma trilha como cena** para reaproveitar: botão direito no nó `Trilha_01` → **Salvar Ramo como Cena** →
   `Cenarios/Mapa/Trilha3x20.tscn`. Depois é só arrastar o arquivo como qualquer asset.
3. **Material dedicado por tamanho** (o mais limpo se houver muitas trilhas iguais): na aba Arquivos, botão direito
   em `ps1_cobblestone.tres` → **Duplicar...** → nome `ps1_cobblestone_3x20.tres` → abra e ajuste o `escala_uv`. Todas
   as trilhas 3×20 usam esse material, sem "Tornar Único".

Para **grama** é igual, com `ps1_grama.tres`. Para **misturar** (ex.: cobblestone com falhas de grama), ponha remendos
de grama a **Y = 0.04** por cima da trilha.

### 6.4 Outras formas de preencher o chão
| Forma | Quando usar |
|---|---|
| **PlaneMesh + material** (6.2) | trilhas, pátios, praças. A melhor para PS1 |
| **CSGBox3D** com material | degraus baixos, canteiros elevados. Marque **Use Collision**. Mesma regra do `escala_uv` (e não fica subdividido: use só em peças pequenas, ≤ 4 m) |
| **Props espalhados** (seção 7) | capim, espinhos, folhas e terra quebram a "grama perfeita" |
| Pedir um modelo no Blender | caminhos tortos, muros longos, relevo novo |

---

## 7. Preencher o terreno rápido

Colocar 300 coisas à mão leva horas. Use os três "pincéis" prontos:

### 7.1 Espalhador (`EspalharNaColina`) — capim, espinhos, flores, pedras, cruzes
É o que espalha as cruzes e os lírios da colina. Ele sorteia pontos num **anel** em volta do nó, **joga um raio para
baixo** para achar o chão e cria tudo como **MultiMesh** (muito leve).

![Espalhador de cruzes no Inspetor](img/editor_cruzes.png)
*O nó `CruzesDaEncosta` e os parâmetros do espalhador.*

**Passo a passo para espalhar capim seco no cemitério:**
1. Selecione `Colina/CruzesDaEncosta` → **Ctrl+D**. Arraste a cópia para dentro de `Cemiterio` e renomeie
   `CapimDoCemiterio`.
2. Posicione o nó no **centro** da área a cobrir (ex.: `Position = (0, 0, 0)`).
3. No Inspetor:
   | Parâmetro | Valor sugerido | O que é |
   |---|---|---|
   | **Modelo** | `props/capim_seco.glb` | o `.glb` a espalhar (todas as variantes dentro dele são sorteadas) |
   | **Quantidade** | 400 | quantas cópias |
   | **Semente** | qualquer número | muda o sorteio (mesma semente = mesma distribuição sempre) |
   | **Raio Min / Raio Max** | 0 / 35 | anel em volta do nó |
   | **Largura Trilha** | 4 (ou 0 para nenhuma) | faixa livre, na **Direção Trilha** |
   | **Trilha Inteira** | ligado se a trilha atravessa a área toda | |
   | **Escala Min / Max** | 0.8 / 1.3 | |
   | **Altura Min / Max** | −1 / 1 | só aceita chão nessa altura (no cemitério, evita cair na escadaria) |
   | **Colisao Caixa** | `(0, 0, 0)` para capim; `(0.5, 3, 0.4)` para cruzes | caixa de colisão por cópia |
4. Rode (F6) para ver: **o espalhador só aparece com o jogo rodando** (ele precisa do chão com física).

Faça um espalhador por tipo (capim, espinhos A, espinhos B, monte de folhas, rochas pequenas). Valores que ficam
bonitos num cemitério de ~120 × 80 m: capim 400, espinhos 120, folhas 40, rochas pequenas 60.

> O espalhador **não desvia** de lápides e mausoléus (vai pôr capim encostado, o que fica natural). Para não ter capim
> **em cima** da trilha de cobblestone, use a faixa de trilha, ou deixe a trilha 2 cm acima (o capim nasce no chão e a
> trilha cobre a base).

### 7.2 Fileira (`Fileira`) — lápides alinhadas, cercas
Enfileira cópias de **uma cena** ao longo do eixo X do nó, a cada `passo` metros. As cópias aparecem no editor.
1. `Cemiterio` → **+** → `Node3D`, renomeie `FileiraLapides_01`.
2. No Inspetor, **Script** → Carregar → `Cenarios/fileira.gd`.
3. **Cena**: arraste `lapide_media.glb` para o campo (ou "Carregar"). **Quantidade**: 8. **Passo**: 2.5.
4. Gire o nó no Y para orientar a fileira. Faça várias fileiras com Ctrl+D e mude a cena de algumas (grande, pequena).

Limitação: numa fileira todas ficam iguais e alinhadas. Para um cemitério "velho", depois de acertar a disposição
você pode **trocar a fileira por cópias soltas**: crie as lápides à mão nos mesmos pontos e gire cada uma uns 3–10°.

### 7.3 Floresta falsa (`FlorestaFalsa`) — já está no mapa
Selecione `FlorestaFalsa` e veja os parâmetros (print da seção 2):
| Parâmetro | Efeito |
|---|---|
| **Arvores** | lista de cenas sorteadas. Repetir uma cena = ela aparece mais |
| **Extras** | espinhos/capim/rochas na faixa (mais esparsos) |
| **Tamanho** | retângulo **livre** do mapa (X, Z) em volta do nó |
| **Faixa** | profundidade da floresta em volta |
| **Quantidade Arvores / Extras** | densidade |
| **Parede Invisivel** | impede o Player de entrar na mata |
| **Fundo Sombra / Cor / Altura** | parede escura baixa atrás de tudo |

Se aumentar o cemitério para além de X ±60 ou Z +40, aumente o **Tamanho** da floresta (e o terreno — me peça).

---

## 8. Cercas e portões

### 8.1 Cerca
- `CercaSegmento.tscn` tem **2 m** e começa na origem, indo para **+X**. Para uma cerca reta, use uma **Fileira** com
  **Cena = CercaSegmento.tscn**, **Passo = 2**, **Quantidade = comprimento ÷ 2**.
- Para virar a esquina, faça outra fileira começando **no fim** da anterior, girada 90° no Y.
- Deixe um **vão** do tamanho do portão: 2,8 m (duplo) ou 1,1 m (simples).

### 8.2 Portões — como funcionam
`PortaoDuplo.tscn` e `PortaoSimples.tscn` usam o script `Cenarios/Cemiterio/portao.gd`:
- O portão fica **fechado** (com colisão) até o Player chegar perto (área `Alcance`) e apertar **E**.
- **Só abre por um lado** (`lado_abre`). Do outro lado aparece "Não abre por este lado".
- Ao abrir, as folhas giram para **longe** de quem empurrou e ficam abertas para sempre (atalho).

![Portão no Inspetor](img/editor_portao.png)
*O portão de entrada da vitrine selecionado: `Aberto`, `Lado Abre`, `Angulo Aberto`, `Tempo Abrir` e os textos.*

| Parâmetro | Valores |
|---|---|
| **Aberto** | ligado = já começa aberto |
| **Lado Abre** | **Frente (+Z)** ou **Trás (−Z)**: de qual lado o Player precisa estar |
| **Angulo Aberto** | quanto as folhas giram (100°) |
| **Tempo Abrir** | duração da animação (1,6 s) |
| **Texto Abrir / Texto Trancado** | as dicas que aparecem |

**Como saber qual lado é a "frente (+Z)" do portão:**
1. Selecione o portão, aperte **W** e **T** (eixos locais).
2. A **seta azul** aponta para o lado **+Z** (frente). Se o Player deve abrir vindo desse lado, `Lado Abre = Frente`.
3. Teste sempre os dois lados com F6.

**Exemplo — o atalho do portão norte (do mapflow):** ele deve abrir "pelo lado da colina" e ficar como atalho para a
fogueira. Ponha o portão no vão da cerca, gire para a seta azul apontar para a colina e use `Lado Abre = Frente`.

### 8.3 Portão + NavMesh (importante!)
A navegação dos inimigos é montada **quando o mapa carrega**, com os portões **fechados**. Se o portão abrir depois,
os inimigos ainda acham que ali é parede. Para atualizar, **ligue o sinal do portão à navegação** (uma vez por
portão):
1. Selecione o portão → aba **Sinais** (ao lado do Inspetor).
2. Duplo clique em **`aberto_agora(portao)`**.
3. Na janela, escolha o nó **`Navegacao`**, e em **Método Receptor** escreva **`reassar`** → **Conectar**.

O portão avisa só **depois** de terminar de abrir, e a navegação é refeita em segundo plano (testado: antes de abrir
o caminho parava na cerca; depois atravessava o portão).

---

## 9. Altar da Madona (checkpoint)

- Arraste `Cenarios/Cemiterio/AltarMadona.tscn` para o cemitério, com o **braseiro (frente, +Z)** virado para onde
  o jogador chega.
- **Aceso** (Inspetor): desligado = começa apagado (o jogador acende com E); ligado = já começa aceso.
- **Funciona como bonfire:** acender faz do altar o ponto de respawn. Com ele aceso, **E = descansar**: vida,
  stamina e Fervor cheios e **todos os inimigos renascem** no lugar onde você os colocou. Ao **morrer**, aparece
  "VOCÊ MORREU" e você volta na frente do último altar aceso (vida e stamina cheias; o Fervor fica como estava), com
  os inimigos renascidos. Sem nenhum altar aceso, você volta onde o Player começa a cena.
- Não precisa configurar nada: qualquer inimigo posto na cena entra no renascimento sozinho. (Mudanças feitas no
  Inspetor nos nós **filhos** do inimigo, como a vida no `health_component`, se perdem ao renascer; as do nó
  principal, como Detection Radius, ficam.)
- Vários altares no mapa: vale o último aceso ou usado para descansar.
- Deixe ~3 m livres na frente do braseiro (a área de interação tem 2 m de raio).

---

## 10. Inimigos

### 10.1 Colocar
1. Crie um grupo `Cemiterio/Inimigos` (Node3D).
2. Arraste `Personagens/Inimigos/Sacrificado/Sacrificado.tscn` (fraco, lento, combo de garras) ou
   `Personagens/Inimigos/CultistaMoloch/CultistaMoloch.tscn` (elite: machado, giratório, bote) para a viewport.
3. **PgDn** para encostar no chão (ou Y = 0.1 — ele cai sozinho ao começar).
4. **Gire no Y** para onde ele "olha" parado.
5. A posição onde você o coloca é o **ponto de spawn**: ele volta para lá quando o Player foge.

### 10.2 Duplicar
Selecione → **Ctrl+D** → arraste. Cada cópia é independente (vida, postura, IA). Não precisa fazer mais nada: os
inimigos já estão no grupo `enemy` (lock-on) e o Player no grupo `player`.

![Inimigo no Inspetor](img/editor_inimigo.png)
*Um Sacrificado selecionado: os parâmetros da IA estão no Inspetor.*

### 10.3 Parâmetros úteis (Inspetor)
| Parâmetro | Padrão | O que é |
|---|---|---|
| **Detection Radius** | 8 m | distância em que ele percebe o Player |
| **Leash Range** | 15 m | se o Player se afastar mais que isso do spawn, ele desiste e volta |
| **Chase Speed** | 1,2 (Sacrificado) / 1,0 (Cultista) | velocidade de perseguição |
| **Attack Radius / Attack Cooldown** | ver CLAUDE.md, Tabela de combate | não mude sem atualizar a tabela |
| `health_component` → **Max Health** | 100 / 350 | vida (nó filho) |

### 10.4 Dicas de posicionamento (soulslike)
- **Emboscadas:** atrás de mausoléus e ruínas, com Detection Radius 5–6 (só percebe de perto).
- **Grupos pequenos:** 2–3 Sacrificados juntos; o Cultista sozinho, num espaço aberto (o giratório precisa de espaço).
- **Leash:** em áreas pequenas, leash 15–20; inimigos que guardam um portão, leash 8.
- **Nunca** dentro de colisão (lápide, mausoléu) nem em cima da escadaria (ele pode cair da rampa).
- **Desempenho:** 10–15 inimigos no mapa inteiro é tranquilo; mais de ~6 perseguindo ao mesmo tempo começa a pesar.

---

## 11. NavMesh

### 11.1 Como funciona neste projeto
- O nó **`Navegacao`** (NavigationRegion3D) tem o script `Cenarios/assar_navmesh.gd`.
- **Ao carregar o mapa**, ele monta a malha de navegação a partir das **colisões estáticas** de tudo dentro da raiz
  do mapa (a raiz `MapaJogo` está no grupo `navegavel`). Leva ~1 s, em segundo plano.
- Por isso **você não precisa "assar" nada no editor**: qualquer objeto com colisão que você puser no cemitério já
  vira obstáculo, e o chão do terreno/escadaria vira caminho.
- **Textura não importa** (cobblestone, grama): a navegação só olha a **colisão**. A trilha de cobblestone é só
  visual; o inimigo anda pelo `Terreno` embaixo dela.

![Navegacao no Inspetor](img/editor_navegacao.png)
*O nó `Navegacao`. Não aperte "Assar NavigationMesh" no editor (o jogo monta de novo de qualquer forma, e o bake
salvo deixaria a cena pesada).*

### 11.2 Ver a navegação no jogo
Menu **Depuração → Navegação Visível** (Visible Navigation) e rode. O chão andável aparece em **azul/ciano**.
Onde não há azul, o inimigo não anda. (Desligue depois, como o Visible Collision Shapes.)

### 11.3 Problemas e soluções
| Sintoma | Causa | Solução |
|---|---|---|
| Inimigo fica parado ou volta ao spawn sem perseguir | sem malha (cena sem `Navegacao`, ou a região ficou vazia) | conferir que o mapa tem o nó `Navegacao` com o script `assar_navmesh.gd` e que a **raiz** está no grupo `navegavel` (aba **Grupos**). Esse script já corrige o bug do Godot 4.7 em que a malha montada não chegava ao servidor |
| Inimigo não passa por um portão aberto | malha montada com o portão fechado | ligar `aberto_agora` → `Navegacao.reassar` (seção 8.3) |
| Inimigo não passa entre dois objetos | vão menor que ~1 m (raio do agente 0,5 m) | afaste os objetos (≥ 1,2 m) |
| Inimigo atravessa um objeto | objeto **sem colisão** (capim, ossos, folhas, lírios) | normal. Se precisar bloquear, use um prop com colisão |
| Inimigo não sobe numa plataforma/escada | degraus sem rampa (> 25 cm) ou rampa > 40° | pôr uma **rampa invisível** (StaticBody3D + CollisionShape3D Box inclinada, sem malha), como no mausoléu e na escadaria |
| Inimigo some na mata | não deveria: a floresta tem parede invisível | conferir se a `FlorestaFalsa` está com **Parede Invisivel** ligada e o **Tamanho** cobre o mapa |
| Objeto novo não vira obstáculo | ele está **fora** da raiz do mapa, ou não tem colisão | ponha dentro de `Cemiterio`; confira com Visible Collision Shapes |
| Muitas mudanças em jogo (portões, pontes) | — | chame `reassar()` no nó `Navegacao` |

---

## 12. Player, iluminação e lua

- **Onde o jogo começa:** mova o nó **`Player`** (Y = 0.5 acima do chão). Ele precisa continuar no grupo `player`.
- **Menu principal → esta cena:** abra `Menus/MenuPrincipal/MenuPrincipal.tscn`, selecione a raiz e, no Inspetor,
  mude **Cena Jogar** para `res://Cenarios/Mapa/mapa_jogo.tscn`. Para o jogo abrir pelo menu: **Projeto →
  Configurações do Projeto → Aplicação → Executar → Cena Principal** = `MenuPrincipal.tscn`.
- **Noite** (nó `Ambiente` → Environment): **Ambient Light** (energia 0,6, azulado), **Fog** (densidade 0,014, cor
  quase preta). Mais névoa = mais clima e menos visibilidade; não passe de 0,03.
- **Lua:** a lua é desenhada pelo céu (`Ambiente → Environment → Sky → Sky Material`): **Lua Elevacao** (26°) e
  **Lua Azimute** (0 = norte). A luz `LuzDaLua` aponta da mesma direção. Se mudar a igreja de lugar, recalcule a
  elevação para a lua continuar atrás da torre (ou me peça).
- **Luz de tochas/braseiros extras:** `OmniLight3D` laranja (energia 1–2, alcance 5–7). Poucas! Cada luz pesa.

---

## 13. Otimização e boas práticas

1. **Muitos objetos iguais = espalhador ou floresta (MultiMesh)**, não 300 nós soltos. 300 capins em MultiMesh custam
   quase o mesmo que 1.
2. **Colisão só no que precisa.** Capim, folhas, ossos, lírios: sem colisão (já vêm assim).
3. **Sombras:** só a `LuzDaLua` tem sombra (até 80 m). Não ligue sombra em OmniLights.
4. **Planos grandes sempre subdivididos** (~1 m por célula) por causa do tremor PS1.
5. **A névoa esconde a distância** — use isso para não precisar decorar longe.
6. **Medir o desempenho:** com o jogo rodando, aba **Depurador → Monitores**: veja **FPS**, **Draw Calls** e
   **Objetos**. O mapa atual roda a 60 fps; se cair abaixo de ~50, diminua espalhadores/floresta.
7. **Escala uniforme**, rotação só no Y, objetos sempre encostados no chão (PgDn).
8. **Trave** (cadeado) o terreno e o que já está pronto.
9. **Salve sempre** (Ctrl+S) e **faça commit no Git** antes de mudanças grandes (`git add -A` e
   `git commit -m "cemitério: lápides"` no Git Bash). Se algo quebrar, dá para voltar.
10. **Não edite** arquivos `.glb` por dentro do Godot (as mudanças se perdem na reimportação). Ajuste a instância
    (posição, escala) ou peça o modelo alterado no Blender.
11. **Trabalhe por partes:** esconda (olho) os grupos que não está editando; a viewport fica mais leve.
12. **Variedade barata:** gire no Y, escale 0,9–1,2, alterne as variantes (lápide grande/média/pequena), incline
    algumas lápides 3–8° (rotação X ou Z) para parecerem antigas.

---

## 14. Problemas comuns (FAQ)

| Problema | Solução |
|---|---|
| O chão treme | plano sem subdivisões (seção 6.2, passo 3) |
| O chão pisca (duas texturas brigando) | o plano está exatamente na altura do terreno: suba 2 cm (Y 0.02) |
| A textura ficou enorme ou minúscula | ajuste o `escala_uv` (seção 6.1) e confira se o material é único |
| Mudei uma trilha e todas mudaram | material/malha compartilhados: **Tornar Único** |
| Objeto flutuando / enterrado | PgDn |
| Objeto preto ou rosa | material perdido: reimporte o `.glb` (botão direito → Reimportar) ou me avise |
| Caixas azuis por cima de tudo | Depuração → desmarcar **Visible Collision Shapes** |
| O espalhador não aparece no editor | normal: ele só aparece com o jogo rodando |
| Inimigo não persegue | seção 11.3; confira também o **Detection Radius** e se o Player está no grupo `player` |
| Portão não abre | lado errado (seção 8.2) ou o Player longe demais (área `Alcance`) |
| "Não abre por este lado" nos dois lados | o portão está girado: confira a seta azul local |
| Player atravessa uma parede | o objeto não tem colisão (prop de vegetação) ou é a igreja por fora das caixas |
| Player não sobe num degrau | falta rampa invisível (seção 11.3) |
| A cena não abre / erro vermelho | leia a aba **Saída**; desfaça a última mudança (Ctrl+Z) ou volte o commit |

---

## 15. Checklist antes de entregar

- [ ] Cemitério montado dentro do nó `Cemiterio`, tudo encostado no chão.
- [ ] Trilhas de cobblestone com subdivisões e Y = 0,02.
- [ ] Altar da Madona no caminho do jogador (apagado no início).
- [ ] Portões com o `Lado Abre` certo e o sinal `aberto_agora` ligado ao `Navegacao.reassar`.
- [ ] Inimigos espalhados, testados com **Navegação Visível**.
- [ ] Player no começo do cemitério; menu principal apontando para `mapa_jogo.tscn`.
- [ ] 60 fps no Monitor (Depurador → Monitores).
- [ ] Visible Collision Shapes e Navegação Visível **desligados**.
- [ ] Commit no Git.

**Na próxima sessão:** o chefe final na arena (o marcador `Colina/SpawnChefe` já marca o centro dela) e o descanso no
altar (respawn + inimigos renascendo).
