# Datos de Despliegue — JoyfeGame

- **Red testnet:** Sepolia (`Chain ID: 11155111`)
- **EOA del despliegue (`Owner`):** `0x1A76A455816C2EEecFfC62A25E34Db6bc12841bC`
- **EOA de pruebas (`Jugador`):** `0xE9556D9976a7369536f0708Fc28B47aa7e490804`

## Contratos desplegados

| Contrato | Address | Verificado |
| --- | --- | --- |
| `JoyfeToken` | `0xBe919aec93dCa65e2cAE0A0E024a115f87425Fe5` | Sí ([Etherscan](https://sepolia.etherscan.io/address/0xBe919aec93dCa65e2cAE0A0E024a115f87425Fe5#code)) |
| `JoyfeWhitelist` | `0xa989C90C72BF89669a5Bf71Cc911B1e4A01D2C2F` | Sí ([Etherscan](https://sepolia.etherscan.io/address/0xa989C90C72BF89669a5Bf71Cc911B1e4A01D2C2F#code)) |
| `JoyfeGame` | `0xc71a739F7FCF4015C9233D96d73DfC866d1B449a` | Sí ([Etherscan](https://sepolia.etherscan.io/address/0xc71a739F7FCF4015C9233D96d73DfC866d1B449a#code)) |

## Evidencias de requisitos (F-1 a F-10)

| Requisito | Prueba realizada | TX hash | Evidencia |
| --- | --- | --- | --- |
| F-1 | Intento de `mint` en `JoyfeToken` desde cuenta no autorizada (revertido) | `0x54441399d76e72f6418a8a2db7d98a5d0c3573117b4b41af56ef09e70dad0481` | [Ver captura](Evidencias/F-01_mint_rechazado.png) |
| F-2 | Gestión de whitelist en `JoyfeWhitelist` con `0x000...1234`: `allowAddress` (`isAllowed = true`) y `banAddress` (`isBanned = true`) | `allowAddress`: `0xd1257948be8a77b9e8093c392bd2f32e577bb2930ff290f4e0da004fdcb92948` <br> `banAddress`: `0x1751b5bf067ed1db9c2fac60995e84f2227d92fd03eaba1d5668032009d9862e` | [Allowed](Evidencias/F-02_whitelist_allowed.png) · [Banned](Evidencias/F-02_whitelist_banned.png) |
| F-3 | Gestión de jugadores desde `JoyfeGame` (`Owner`): `allowPlayer` para `Jugador` y `banPlayer` para `0x000...2222` | `allowPlayer`: `0x7e7f9afa08e8983b99da6e7031c38af8bddb351853de041bd020a8094c82183e` <br> `banPlayer`: `0x19bf8948a98f955855c21495372bf6f263b7d7034b7bcfab28646abfe93c0ca4` | [Allow](Evidencias/F-03_allow_player.png) · [Ban](Evidencias/F-03_ban_player.png) |
| F-4 | Intento de registro rechazado sin permiso (`JoyfeGame__PlayerNotAllowed`) y posterior registro válido con alias `neo` desde `Jugador` | Rechazo: `0xcb88cb8a95f848a1ae8f24bdf48ee32e7c95ebcba0c711a072289e741773f3a9` <br> Registro válido: `0x70cb8347786288917cc4dc695c3b8812f45448b6c3d9690e3a2dde7d7ddceabf` | [Rechazado](Evidencias/F-04_registro_rechazado.png) · [Válido](Evidencias/F-04_registro_jugador.png) |
| F-5 | Swap `buyJoy` desde `Jugador` enviando `0.001 ETH` y recibiendo `1 JOY` (`1 ETH = 1.000 JOY`) | `0x2a6889ce80c98d06da976e81329a1c9c1ca96ce08ac39d0425f2b1d1b911bc77` | [Ver captura](Evidencias/F-05_swap.png) |
| F-6 | Creación del ítem `Espada` (ID `1`, precio `0.5 JOY`, stock `5`) y cambio de estado con `setItemActive` (`false` y reactivación `true`) | `createItem`: `0x6e38454e14e8320c83080ef411b05c46478324268adf0f10b90a4f4bc4549f1a` <br> `setItemActive(false)`: `0x13baa7a26957c3c9d65be57a67928f113e95db5879f0b755ae8ea9cfa9999811` <br> `setItemActive(true)`: `0x838e39a4df42a38abb3ecf1dd686308bfed5f8bf653ff1fc41026e6da88eb23a` | [Crear](Evidencias/F-06_crear_item.png) · [Estado](Evidencias/F-06_activar_desactivar_item.png) |
| F-7 | Aprobación `approve` de `JOY` en `JoyfeToken` para `JoyfeGame` y compra del ítem `1` con `buyItem(1)` desde `Jugador` | `approve`: `0xac62cbbe96e4fdb91efc994a819654b0a915e105cc4c76e04e93b1f49ae4dff2` <br> `buyItem`: `0x515b97cb8db6651a37ca09ebc679577158e4d1d5325a2258a08b2fd6f2501c97` | [Approve](Evidencias/F-07_approve_joy.png) · [Compra](Evidencias/F-07_compra_item.png) |
| F-8 | Consultas `getPlayerProfile` (`neo`, `1` ítem comprado, nivel `1`, registrado `true`) y `getPlayerInventory` (`[1]`) | `N/A (consultas view)` | [Perfil](Evidencias/F-08_perfil.png) · [Inventario](Evidencias/F-08_inventario.png) |
| F-9 | Segundo `buyJoy` de `0.001 ETH` que alcanza el umbral (`0.002 ETH`) y dispara la retirada automática de fondos hacia `Owner` | `0x96fa9ee25155dbdc7786d1f4f43763b12c6cb7b42a846e13de05d5f667d84db1` | [Ver captura](Evidencias/F-09_retirada_automatica.png) |
| F-10 | Funcionalidad libre `levelUp` desde `Jugador` (coste `1 JOY`) y verificación del aumento a nivel `2` en `getPlayerProfile` | `0x2007f6376474cc8d20a29f55bcf994b47bbc29fa23abbf71fa2a81b261703542` | [TX levelUp](Evidencias/F-10_level_up.png) · [Nivel 2](Evidencias/F-10_perfil_nivel2.png) |

## Capturas de evidencias

### F-1 · Autorización de minteo
![F-1 Rechazo de mint](Evidencias/F-01_mint_rechazado.png)

### F-2 · Gestión de whitelist
![F-2 Whitelist allowed](Evidencias/F-02_whitelist_allowed.png)
![F-2 Whitelist banned](Evidencias/F-02_whitelist_banned.png)

### F-3 · Gestión de jugadores desde JoyfeGame
![F-3 Allow player](Evidencias/F-03_allow_player.png)
![F-3 Ban player](Evidencias/F-03_ban_player.png)

### F-4 · Registro de jugador
![F-4 Registro rechazado](Evidencias/F-04_registro_rechazado.png)
![F-4 Registro válido](Evidencias/F-04_registro_jugador.png)

### F-5 · Swap ETH a JOY
![F-5 Swap ETH a JOY](Evidencias/F-05_swap.png)

### F-6 · Catálogo de ítems
![F-6 Crear ítem](Evidencias/F-06_crear_item.png)
![F-6 Activar y desactivar ítem](Evidencias/F-06_activar_desactivar_item.png)

### F-7 · Aprobación y compra de ítem
![F-7 Approve JOY](Evidencias/F-07_approve_joy.png)
![F-7 Compra de ítem](Evidencias/F-07_compra_item.png)

### F-8 · Consultas de perfil e inventario
![F-8 Perfil del jugador](Evidencias/F-08_perfil.png)
![F-8 Inventario del jugador](Evidencias/F-08_inventario.png)

### F-9 · Retirada automática al alcanzar umbral
![F-9 Retirada automática](Evidencias/F-09_retirada_automatica.png)

### F-10 · Funcionalidad libre (`levelUp`)
![F-10 Transacción levelUp](Evidencias/F-10_level_up.png)
![F-10 Perfil actualizado a nivel 2](Evidencias/F-10_perfil_nivel2.png)
