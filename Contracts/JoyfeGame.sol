// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

// ============================================================================
// Errores
// ============================================================================

/// @notice Se lanza cuando se proporciona la dirección cero donde se requiere una dirección válida.
error JoyfeGame__ZeroAddress();

/// @notice Se lanza cuando el umbral de retirada configurado al desplegar es cero.
error JoyfeGame__InvalidThreshold();

/// @notice Se lanza cuando un jugador intenta realizar una acción que requiere registro sin estar registrado.
/// @param player Dirección del jugador no registrado.
error JoyfeGame__PlayerNotRegistered(address player);

/// @notice Se lanza cuando una cuenta no está permitida en JoyfeWhitelist.
/// @param player Dirección que carece del estado Allowed.
error JoyfeGame__PlayerNotAllowed(address player);

/// @notice Se lanza cuando una cuenta baneada intenta registrarse o interactuar con el juego.
/// @param player Dirección del jugador baneado.
error JoyfeGame__PlayerBanned(address player);

/// @notice Se lanza cuando una cuenta ya registrada intenta volver a registrarse.
/// @param player Dirección del jugador ya registrado.
error JoyfeGame__PlayerAlreadyRegistered(address player);

/// @notice Se lanza cuando un jugador intenta registrarse con un alias vacío.
error JoyfeGame__EmptyAlias();

/// @notice Se lanza cuando se llama a `buyJoy` con `msg.value == 0`.
error JoyfeGame__ZeroEthSent();

/// @notice Se lanza cuando se crea un ítem con un nombre vacío.
error JoyfeGame__EmptyItemName();

/// @notice Se lanza cuando se crea un ítem con un precio de cero JOY.
error JoyfeGame__InvalidItemPrice();

/// @notice Se lanza cuando se referencia un ID de ítem que no existe en el catálogo.
/// @param itemId ID del ítem inexistente.
error JoyfeGame__ItemDoesNotExist(uint256 itemId);

/// @notice Se lanza cuando se intenta comprar un ítem que actualmente está inactivo.
/// @param itemId ID del ítem inactivo.
error JoyfeGame__ItemNotActive(uint256 itemId);

/// @notice Se lanza cuando se intenta comprar un ítem sin stock disponible.
/// @param itemId ID del ítem agotado.
error JoyfeGame__ItemOutOfStock(uint256 itemId);

/// @notice Se lanza cuando una llamada `transferFrom` del ERC-20 devuelve falso.
error JoyfeGame__TokenTransferFailed();

/// @notice Se lanza cuando falla la transferencia automática de ETH al propietario.
error JoyfeGame__EthWithdrawalFailed();

// ============================================================================
// Interfaces
// ============================================================================

/**
 * @title IJoyfeToken
 * @author vmartmaz
 * @notice Interfaz mínima para interactuar con el contrato ERC-20 JoyfeToken.
 */
interface IJoyfeToken {
    /// @notice Acuña tokens JOY para una dirección destinataria.
    /// @param _to Dirección destinataria.
    /// @param _amount Cantidad de tokens JOY a acuñar (18 decimales).
    function mint(address _to, uint256 _amount) external;

    /// @notice Transfiere tokens JOY en nombre de un jugador tras una aprobación ERC-20 previa.
    /// @param _from Dirección que paga los tokens.
    /// @param _to Dirección que recibe los tokens.
    /// @param _amount Cantidad de tokens JOY a transferir (18 decimales).
    /// @return Verdadero si la transferencia se realizó correctamente.
    function transferFrom(
        address _from,
        address _to,
        uint256 _amount
    ) external returns (bool);
}

/**
 * @title IJoyfeWhitelist
 * @author vmartmaz
 * @notice Interfaz mínima para interactuar con el contrato JoyfeWhitelist.
 */
interface IJoyfeWhitelist {
    /// @notice Permite una dirección en la lista blanca.
    /// @param _account Dirección a permitir.
    function allowAddress(address _account) external;

    /// @notice Banea una dirección en la lista blanca.
    /// @param _account Dirección a banear.
    function banAddress(address _account) external;

    /// @notice Devuelve si una dirección tiene actualmente el estado Allowed.
    /// @param _account Dirección a consultar.
    /// @return Verdadero si está permitida, falso en caso contrario.
    function isAllowed(address _account) external view returns (bool);

    /// @notice Devuelve si una dirección tiene actualmente el estado Banned.
    /// @param _account Dirección a consultar.
    /// @return Verdadero si está baneada, falso en caso contrario.
    function isBanned(address _account) external view returns (bool);
}

// ============================================================================
// Contrato
// ============================================================================

/**
 * @title JoyfeGame
 * @author vmartmaz
 * @notice Contrato principal para la economía on-chain de JoyfeGame, perfiles de jugadores, tienda de ítems,
 *         progresión de niveles y retirada automática de ETH por umbral.
 * @dev Se coordina con `JoyfeToken` para el acuñado/pagos en JOY y con `JoyfeWhitelist` para el control de acceso.
 *      No se almacenan datos personales on-chain; los jugadores se identifican únicamente por dirección de cartera y alias.
 */
contract JoyfeGame is Ownable {
    // ========================================================================
    // Declaraciones de tipos
    // ========================================================================

    /// @notice Perfil de juego on-chain de un jugador registrado (sin datos personales almacenados).
    /// @dev Registra alias seudónimo, marca de tiempo de registro, total de compras, nivel e indicador de existencia.
    struct Player {
        string aliasName; // Alias seudónimo dentro del juego elegido por el jugador
        uint256 registeredAt; // Marca de tiempo del bloque en el que se registró el jugador
        uint256 itemsPurchased; // Número total de ítems del catálogo comprados por el jugador
        uint256 level; // Nivel actual del jugador dentro del juego (comienza en 1)
        bool exists; // Indicador de si el jugador se ha registrado
    }

    /// @notice Ítem del catálogo disponible para compra utilizando tokens JOY.
    /// @dev Los IDs de ítems comienzan en 1; un ID igual a 0 indica un ítem inexistente.
    struct Item {
        uint256 id; // Identificador único del ítem (comienza en 1)
        string name; // Nombre visible del ítem
        uint256 price; // Precio en tokens JOY (18 decimales)
        uint256 stock; // Unidades disponibles restantes para compra
        bool active; // Indica si el ítem está actualmente disponible para la venta
    }

    // ========================================================================
    // Variables de estado
    // ========================================================================

    /// @notice Tipo de cambio fijo: 1 ETH = 1000 JOY (ambos utilizan 18 decimales).
    uint256 public constant EXCHANGE_RATE = 1000;

    /// @notice Coste fijo en JOY necesario para subir 1 nivel de jugador (1 JOY, 18 decimales).
    uint256 public constant LEVEL_UP_COST = 1 * 10 ** 18;

    /// @notice Referencia al contrato ERC-20 JoyfeToken.
    IJoyfeToken public immutable joyfeToken;

    /// @notice Referencia al contrato de control de acceso JoyfeWhitelist.
    IJoyfeWhitelist public immutable joyfeWhitelist;

    /// @notice Saldo mínimo de ETH (en wei) que activa la retirada automática al propietario.
    uint256 public immutable withdrawThreshold;

    /// @notice Siguiente ID de ítem que se asignará al crear un nuevo ítem del catálogo.
    uint256 public nextItemId = 1;

    /// @dev Mapeo desde la dirección del jugador hasta su perfil on-chain.
    mapping(address player => Player profile) private _players;

    /// @dev Mapeo desde el ID del ítem hasta los detalles del ítem del catálogo.
    mapping(uint256 itemId => Item item) private _items;

    /// @dev Mapeo desde la dirección del jugador hasta la lista de IDs de ítems comprados.
    mapping(address player => uint256[] itemIds) private _playerInventory;

    // ========================================================================
    // Eventos
    // ========================================================================

    /// @notice Se emite cuando el propietario permite una dirección de jugador a través de JoyfeGame.
    /// @param player Dirección del jugador permitido.
    event PlayerAllowed(address indexed player);

    /// @notice Se emite cuando el propietario banea una dirección de jugador a través de JoyfeGame.
    /// @param player Dirección del jugador baneado.
    event PlayerBanned(address indexed player);

    /// @notice Se emite cuando un usuario permitido se registra como jugador.
    /// @param player Dirección del jugador recién registrado.
    /// @param aliasName Alias seudónimo elegido por el jugador.
    /// @param registeredAt Marca de tiempo del bloque del registro.
    event PlayerRegistered(
        address indexed player,
        string aliasName,
        uint256 registeredAt
    );

    /// @notice Se emite cuando un jugador registrado compra tokens JOY con ETH.
    /// @param player Dirección del comprador.
    /// @param ethAmount Cantidad de ETH enviada (en wei).
    /// @param joyAmount Cantidad de tokens JOY acuñados (18 decimales).
    event JoyPurchased(
        address indexed player,
        uint256 ethAmount,
        uint256 joyAmount
    );

    /// @notice Se emite cuando el propietario crea un nuevo ítem en el catálogo.
    /// @param itemId ID único asignado al ítem.
    /// @param name Nombre del ítem.
    /// @param price Precio del ítem en JOY (18 decimales).
    /// @param stock Stock inicial del ítem.
    event ItemCreated(
        uint256 indexed itemId,
        string name,
        uint256 price,
        uint256 stock
    );

    /// @notice Se emite cuando el propietario activa o desactiva un ítem del catálogo.
    /// @param itemId ID del ítem actualizado.
    /// @param active Nuevo estado de actividad.
    event ItemStatusUpdated(uint256 indexed itemId, bool active);

    /// @notice Se emite cuando un jugador registrado compra un ítem del catálogo usando tokens JOY.
    /// @param player Dirección del comprador.
    /// @param itemId ID del ítem comprado.
    /// @param price Precio pagado en JOY (18 decimales).
    event ItemPurchased(
        address indexed player,
        uint256 indexed itemId,
        uint256 price
    );

    /// @notice Se emite cuando el ETH acumulado alcanza o supera el umbral y se envía al propietario.
    /// @param recipient Dirección del propietario que recibe el ETH retirado.
    /// @param amount Cantidad de ETH transferida (en wei).
    event FundsWithdrawn(address indexed recipient, uint256 amount);

    /// @notice Se emite cuando un jugador registrado sube de nivel pagando tokens JOY.
    /// @param player Dirección del jugador que subió de nivel.
    /// @param newLevel Nivel actualizado del jugador.
    event PlayerLeveledUp(address indexed player, uint256 newLevel);

    // ========================================================================
    // Modificadores
    // ========================================================================

    /// @notice Garantiza que quien llama está registrado, sigue en estado Allowed y no está en estado Banned en JoyfeWhitelist.
    /// @dev Revierte con un error personalizado específico si falla alguna de las tres condiciones.
    modifier onlyRegisteredPlayer() {
        if (!_players[msg.sender].exists) {
            revert JoyfeGame__PlayerNotRegistered(msg.sender);
        }
        if (joyfeWhitelist.isBanned(msg.sender)) {
            revert JoyfeGame__PlayerBanned(msg.sender);
        }
        if (!joyfeWhitelist.isAllowed(msg.sender)) {
            revert JoyfeGame__PlayerNotAllowed(msg.sender);
        }
        _;
    }

    // ========================================================================
    // Funciones
    // ========================================================================

    // ------------------------------------------------------------------------
    // Constructor
    // ------------------------------------------------------------------------

    /// @notice Despliega el contrato JoyfeGame con referencias a JoyfeToken, JoyfeWhitelist y el umbral de ETH.
    /// @dev Valida que ninguna dirección de contrato sea cero y que `_withdrawThreshold` sea mayor que cero.
    /// @param _joyfeToken Dirección del contrato JoyfeToken desplegado.
    /// @param _joyfeWhitelist Dirección del contrato JoyfeWhitelist desplegado.
    /// @param _withdrawThreshold Umbral de saldo en ETH (en wei) para la retirada automática al propietario.
    constructor(
        address _joyfeToken,
        address _joyfeWhitelist,
        uint256 _withdrawThreshold
    ) Ownable(msg.sender) {
        if (_joyfeToken == address(0) || _joyfeWhitelist == address(0)) {
            revert JoyfeGame__ZeroAddress();
        }
        if (_withdrawThreshold == 0) {
            revert JoyfeGame__InvalidThreshold();
        }

        joyfeToken = IJoyfeToken(_joyfeToken);
        joyfeWhitelist = IJoyfeWhitelist(_joyfeWhitelist);
        withdrawThreshold = _withdrawThreshold;
    }

    // ------------------------------------------------------------------------
    // Función receive
    // ------------------------------------------------------------------------

    /// @notice Acepta transferencias directas de ETH y activa la retirada automática si se alcanza el umbral.
    /// @dev Llama a `_checkAndWithdraw()` para aplicar el umbral de retirada on-chain.
    receive() external payable {
        _checkAndWithdraw();
    }

    // ------------------------------------------------------------------------
    // Funciones externas
    // ------------------------------------------------------------------------

    /// @notice Otorga el estado Allowed a un jugador en JoyfeWhitelist.
    /// @dev Restringido a `onlyOwner`. Delega en `joyfeWhitelist.allowAddress`.
    /// @param _player Dirección del jugador a permitir.
    function allowPlayer(address _player) external onlyOwner {
        if (_player == address(0)) {
            revert JoyfeGame__ZeroAddress();
        }

        joyfeWhitelist.allowAddress(_player);

        emit PlayerAllowed(_player);
    }

    /// @notice Banea a un jugador en JoyfeWhitelist.
    /// @dev Restringido a `onlyOwner`. Delega en `joyfeWhitelist.banAddress`.
    /// @param _player Dirección del jugador a banear.
    function banPlayer(address _player) external onlyOwner {
        if (_player == address(0)) {
            revert JoyfeGame__ZeroAddress();
        }

        joyfeWhitelist.banAddress(_player);

        emit PlayerBanned(_player);
    }

    /// @notice Registra a quien llama como jugador de JoyfeGame con un alias seudónimo.
    /// @dev Requiere que quien llama esté en estado Allowed, no esté Banned, no esté registrado previamente y proporcione un alias no vacío.
    /// @param _alias Alias seudónimo del jugador dentro del juego (no utilizar datos personales).
    function registerPlayer(string calldata _alias) external {
        if (_players[msg.sender].exists) {
            revert JoyfeGame__PlayerAlreadyRegistered(msg.sender);
        }
        if (joyfeWhitelist.isBanned(msg.sender)) {
            revert JoyfeGame__PlayerBanned(msg.sender);
        }
        if (!joyfeWhitelist.isAllowed(msg.sender)) {
            revert JoyfeGame__PlayerNotAllowed(msg.sender);
        }
        if (bytes(_alias).length == 0) {
            revert JoyfeGame__EmptyAlias();
        }

        _players[msg.sender] = Player({
            aliasName: _alias,
            registeredAt: block.timestamp,
            itemsPurchased: 0,
            level: 1,
            exists: true
        });

        emit PlayerRegistered(msg.sender, _alias, block.timestamp);
    }

    /// @notice Compra tokens JOY enviando ETH al tipo de cambio fijo de 1 ETH = 1000 JOY.
    /// @dev Restringido a `onlyRegisteredPlayer`. Acuña JOY mediante `JoyfeToken` y comprueba la retirada automática de ETH.
    function buyJoy() external payable onlyRegisteredPlayer {
        if (msg.value == 0) {
            revert JoyfeGame__ZeroEthSent();
        }

        uint256 joyAmount = msg.value * EXCHANGE_RATE;

        emit JoyPurchased(msg.sender, msg.value, joyAmount);

        joyfeToken.mint(msg.sender, joyAmount);
        _checkAndWithdraw();
    }

    /// @notice Crea un nuevo ítem activo en el catálogo del juego.
    /// @dev Restringido a `onlyOwner`. Los IDs de ítems se asignan secuencialmente a partir de 1.
    /// @param _name Nombre visible del ítem.
    /// @param _price Precio del ítem en tokens JOY (18 decimales).
    /// @param _stock Stock inicial disponible del ítem.
    /// @return itemId ID único asignado al ítem recién creado.
    function createItem(
        string calldata _name,
        uint256 _price,
        uint256 _stock
    ) external onlyOwner returns (uint256 itemId) {
        if (bytes(_name).length == 0) {
            revert JoyfeGame__EmptyItemName();
        }
        if (_price == 0) {
            revert JoyfeGame__InvalidItemPrice();
        }

        itemId = nextItemId;
        nextItemId += 1;

        _items[itemId] = Item({
            id: itemId,
            name: _name,
            price: _price,
            stock: _stock,
            active: true
        });

        emit ItemCreated(itemId, _name, _price, _stock);
    }

    /// @notice Activa o desactiva un ítem existente del catálogo.
    /// @dev Restringido a `onlyOwner`. Revierte si `_itemId` no existe.
    /// @param _itemId ID del ítem a actualizar.
    /// @param _active Verdadero para activar la venta del ítem, falso para desactivarlo.
    function setItemActive(
        uint256 _itemId,
        bool _active
    ) external onlyOwner {
        if (_items[_itemId].id == 0) {
            revert JoyfeGame__ItemDoesNotExist(_itemId);
        }

        _items[_itemId].active = _active;

        emit ItemStatusUpdated(_itemId, _active);
    }

    /// @notice Compra un ítem activo del catálogo utilizando tokens JOY.
    /// @dev Restringido a `onlyRegisteredPlayer`. Quien llama debe aprobar previamente a JoyfeGame por al menos `item.price` JOY.
    ///      Sigue el patrón Checks-Effects-Interactions para evitar reentrancy.
    /// @param _itemId ID del ítem del catálogo a comprar.
    function buyItem(uint256 _itemId) external onlyRegisteredPlayer {
        Item storage item = _items[_itemId];
        if (item.id == 0) {
            revert JoyfeGame__ItemDoesNotExist(_itemId);
        }
        if (!item.active) {
            revert JoyfeGame__ItemNotActive(_itemId);
        }
        if (item.stock == 0) {
            revert JoyfeGame__ItemOutOfStock(_itemId);
        }

        uint256 itemPrice = item.price;

        // Efectos
        item.stock -= 1;
        _players[msg.sender].itemsPurchased += 1;
        _playerInventory[msg.sender].push(_itemId);

        emit ItemPurchased(msg.sender, _itemId, itemPrice);

        // Interacciones
        bool success = joyfeToken.transferFrom(
            msg.sender,
            address(this),
            itemPrice
        );
        if (!success) {
            revert JoyfeGame__TokenTransferFailed();
        }
    }

    /// @notice Incrementa en 1 el nivel del jugador que llama a cambio de `LEVEL_UP_COST` tokens JOY.
    /// @dev Restringido a `onlyRegisteredPlayer`. Quien llama debe aprobar previamente a JoyfeGame por al menos `LEVEL_UP_COST` JOY.
    ///      Sigue el patrón Checks-Effects-Interactions para evitar reentrancy.
    function levelUp() external onlyRegisteredPlayer {
        // Efectos
        uint256 newLevel = _players[msg.sender].level + 1;
        _players[msg.sender].level = newLevel;

        emit PlayerLeveledUp(msg.sender, newLevel);

        // Interacciones
        bool success = joyfeToken.transferFrom(
            msg.sender,
            address(this),
            LEVEL_UP_COST
        );
        if (!success) {
            revert JoyfeGame__TokenTransferFailed();
        }
    }

    /// @notice Devuelve el perfil on-chain de un jugador.
    /// @param _player Dirección del jugador a consultar.
    /// @return Struct `Player` asociado a `_player`.
    function getPlayerProfile(
        address _player
    ) external view returns (Player memory) {
        return _players[_player];
    }

    /// @notice Devuelve el array de IDs de ítems del catálogo comprados por un jugador.
    /// @param _player Dirección del jugador a consultar.
    /// @return Array de IDs de ítems propiedad de `_player`.
    function getPlayerInventory(
        address _player
    ) external view returns (uint256[] memory) {
        return _playerInventory[_player];
    }

    /// @notice Devuelve los detalles del catálogo de un ítem específico.
    /// @dev Revierte con `JoyfeGame__ItemDoesNotExist` si el ID del ítem no ha sido creado.
    /// @param _itemId ID del ítem a consultar.
    /// @return Struct `Item` correspondiente a `_itemId`.
    function getItem(uint256 _itemId) external view returns (Item memory) {
        if (_items[_itemId].id == 0) {
            revert JoyfeGame__ItemDoesNotExist(_itemId);
        }
        return _items[_itemId];
    }

    // ------------------------------------------------------------------------
    // Funciones internas
    // ------------------------------------------------------------------------

    /// @notice Transfiere automáticamente todo el saldo de ETH del contrato al propietario cuando se alcanza el umbral.
    /// @dev Lógica puramente on-chain siguiendo Checks-Effects-Interactions. Usa `.call` de bajo nivel para transferir ETH.
    function _checkAndWithdraw() internal {
        uint256 currentBalance = address(this).balance;
        if (currentBalance < withdrawThreshold) {
            return;
        }

        address recipient = owner();

        // Efectos (evento emitido antes de la llamada externa; se revierte automáticamente si la transferencia falla)
        emit FundsWithdrawn(recipient, currentBalance);

        // Interacciones
        (bool success, ) = payable(recipient).call{value: currentBalance}("");
        if (!success) {
            revert JoyfeGame__EthWithdrawalFailed();
        }
    }
}
