# JoyfeGame

## Descripción del proyecto

Proyecto de contratos en Solidity (`^0.8.20`) desplegado en testnet Sepolia. Implementa la lógica on-chain con token ERC-20 propio (`JOY`), control por whitelist, se lleva un registro de jugadores con alias, compra de tokens via ETH, tienda de ítems, retirada automática de fondos y subida de nivel.

## Arquitectura de contratos

El proyecto se organiza en tres contratos ubicados en `Contracts/`:

- **`JoyfeToken.sol`**: token ERC-20 (`JOY`) con 18 decimales. El minteo está restringido para que solo las direcciones autorizadas puedan emitir nuevos tokens.
- **`JoyfeWhitelist.sol`**: gestiona la lista de acceso mediante `allowAddress`, `banAddress`, `isAllowed` e `isBanned`.
- **`JoyfeGame.sol`**: contrato principal que conecta el token y la whitelist. Gestiona permisos de jugadores (`allowPlayer`, `banPlayer`), registro de perfiles (`registerPlayer`), swap de ETH a `JOY` (`buyJoy`), catálogo y compra de ítems (`createItem`, `setItemActive`, `buyItem`), consultas de perfil e inventario (`getPlayerProfile`, `getPlayerInventory`), retirada automática al alcanzar el umbral de ETH y la mecánica adicional de subida de nivel (`levelUp`).

## Decisiones de diseño y seguridad

- **Separación de responsabilidades**: Se divide en tres contratos JoyfeToken, JoyfeWhitelist y JoyfeGame para un mejor mantenimiento y gestion de los permisos. 
- **Control de acceso**: Se usa Ownable de Openzepelin para que opere las funciones de administrador y restinja el minteo del token
- **Validaciones**: Se realizan comprobaciones de dirección cero para evitar fallos y gastar menos gas y errores personalizados (como JoyfeGame__PlayerNotAllowed)
- **Flujo de pagos seguro** Antes de gastar JOY en Joyfe Game se requiere el uso previo de approve en JoyfeToken

## Flujo de despliegue y configuración

1. Se compila y despliega JoyfeToken y Joyfe Whitelist desde la cuenta `Owner`.
2. Se despliega `JoyfeGame` usando las direcciones anteriores.
3. Se dan permisos desde `Owner` para que `JoyfeGame` pueda mintear tokens y gestionar la whitelist
4. Se verifican los tres contratos en Sepolia Etherscan y se prueba con una segunda cuenta (Jugador)


## Pruebas realizadas (F-1 a F-10)

Todas las pruebas se ejecutaron en Sepolia entre las cuentas `Owner` y `Jugador`:

- **F-1**: intento de `mint` en `JoyfeToken` desde cuenta no autorizada; la transacción revierte correctamente.
- **F-2**: alta (`allowAddress`) y baneo (`banAddress`) en `JoyfeWhitelist` sobre `0x000...1234`, comprobando `isAllowed = true` e `isBanned = true`.
- **F-3**: gestión desde `JoyfeGame` por el `Owner` con `allowPlayer` para `Jugador` y `banPlayer` para `0x000...2222`.
- **F-4**: intento de registro sin estar en whitelist (rechazado con `JoyfeGame__PlayerNotAllowed`) y posterior registro válido desde `Jugador` con el alias `neo`.
- **F-5**: swap `buyJoy` enviando `0.001 ETH` desde `Jugador` y recibiendo `1 JOY` (`1 ETH = 1.000 JOY`).
- **F-6**: alta del ítem `Espada` (ID `1`, precio `0.5 JOY`, stock `5`), desactivación con `setItemActive(1, false)` y reactivación con `setItemActive(1, true)`.
- **F-7**: aprobación de `JOY` en `JoyfeToken` (`approve`) y compra del ítem con `buyItem(1)` desde `Jugador`, verificando la bajada de stock.
- **F-8**: consultas `view` en `JoyfeGame` mediante `getPlayerProfile` (alias `neo`, `1` ítem comprado, nivel `1`, registrado `true`) y `getPlayerInventory` (`[1]`).
- **F-9**: segundo `buyJoy` de `0.001 ETH` que alcanza el umbral (`0.002 ETH`) y dispara la transferencia interna automática hacia `Owner`.
- **F-10**: ejecución de `levelUp` desde `Jugador` (coste `1 JOY`) y verificación posterior en `getPlayerProfile` del cambio de nivel `1` a nivel `2`.

## Evidencias

- En [`DATOS.md`](DATOS.md) están recogidas las direcciones de despliegue, los enlaces verificados en Sepolia Etherscan, la tabla resumen de requisitos y los hashes de todas las transacciones.
- En la carpeta [`Evidencias/`](Evidencias/) se encuentran las 17 capturas de Sepolia Etherscan y Remix IDE ordenadas por requisito (`F-01` a `F-10`).