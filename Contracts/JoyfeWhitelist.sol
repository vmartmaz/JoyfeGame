// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

// ============================================================================
// Errores
// ============================================================================

/// @notice Se lanza cuando quien llama no es ni el propietario ni el contrato del juego configurado.
/// @param caller Dirección no autorizada que intentó realizar la llamada.
error JoyfeWhitelist__NotOwnerOrGame(address caller);

/// @notice Se lanza cuando se proporciona la dirección cero donde se requiere una dirección válida.
error JoyfeWhitelist__ZeroAddress();

/// @notice Se lanza cuando se intenta permitir una dirección que actualmente está baneada.
/// @param account Dirección baneada que no puede volver a ser permitida directamente.
error JoyfeWhitelist__AddressIsBanned(address account);

/// @notice Se lanza cuando se intenta permitir una dirección que ya está permitida.
/// @param account Dirección que ya tiene el estado Allowed.
error JoyfeWhitelist__AlreadyAllowed(address account);

/// @notice Se lanza cuando se intenta banear una dirección que ya está baneada.
/// @param account Dirección que ya tiene el estado Banned.
error JoyfeWhitelist__AlreadyBanned(address account);

/// @notice Se lanza cuando se intenta desbanear una dirección que actualmente no está baneada.
/// @param account Dirección que no tiene el estado Banned.
error JoyfeWhitelist__NotBanned(address account);

// ============================================================================
// Contrato
// ============================================================================

/**
 * @title JoyfeWhitelist
 * @author vmartmaz
 * @notice Gestiona los estados de control de acceso (Unregistered, Allowed, Banned) para cuentas de JoyfeGame.
 * @dev Tanto el propietario del contrato como el `gameContract` configurado pueden permitir o banear direcciones.
 *      Una dirección baneada no puede pasar directamente de nuevo a Allowed mediante `allowAddress`;
 *      primero debe ser desbaneada explícitamente por el propietario mediante `unbanAddress`.
 */
contract JoyfeWhitelist is Ownable {
    // ========================================================================
    // Declaraciones de tipos
    // ========================================================================

    /// @notice Estado de acceso de una cuenta dentro de la lista blanca de JoyfeGame.
    enum Status {
        Unregistered,
        Allowed,
        Banned
    }

    // ========================================================================
    // Variables de estado
    // ========================================================================

    /// @notice Dirección del contrato JoyfeGame autorizado para gestionar entradas de la lista blanca.
    address public gameContract;

    /// @dev Mapeo desde la dirección del usuario hasta su estado actual en la lista blanca.
    mapping(address account => Status status) private _statuses;

    // ========================================================================
    // Eventos
    // ========================================================================

    /// @notice Se emite cuando se actualiza la dirección del contrato del juego autorizado.
    /// @param previousGameContract Dirección del contrato del juego configurada anteriormente.
    /// @param newGameContract Nueva dirección del contrato del juego configurada.
    event GameContractUpdated(
        address indexed previousGameContract,
        address indexed newGameContract
    );

    /// @notice Se emite cuando se otorga el estado Allowed a una dirección.
    /// @param account Dirección que fue permitida.
    /// @param updatedBy Propietario o contrato del juego que realizó la acción.
    event AddressAllowed(address indexed account, address indexed updatedBy);

    /// @notice Se emite cuando se coloca una dirección en estado Banned.
    /// @param account Dirección que fue baneada.
    /// @param updatedBy Propietario o contrato del juego que realizó la acción.
    event AddressBanned(address indexed account, address indexed updatedBy);

    /// @notice Se emite cuando una dirección baneada es desbaneada explícitamente por el propietario.
    /// @param account Dirección que fue desbaneada.
    /// @param updatedBy Dirección del propietario que realizó el desbaneo.
    event AddressUnbanned(address indexed account, address indexed updatedBy);

    // ========================================================================
    // Modificadores
    // ========================================================================

    /// @notice Restringe la ejecución al propietario del contrato o al `gameContract` configurado.
    /// @dev Revierte con `JoyfeWhitelist__NotOwnerOrGame` para cualquier otra cuenta.
    modifier onlyOwnerOrGame() {
        if (msg.sender != owner() && msg.sender != gameContract) {
            revert JoyfeWhitelist__NotOwnerOrGame(msg.sender);
        }
        _;
    }

    // ========================================================================
    // Funciones
    // ========================================================================

    // ------------------------------------------------------------------------
    // Constructor
    // ------------------------------------------------------------------------

    /// @notice Despliega el contrato JoyfeWhitelist.
    /// @dev Establece a la cuenta que despliega (`msg.sender`) como propietaria inicial del contrato.
    constructor() Ownable(msg.sender) {}

    // ------------------------------------------------------------------------
    // Funciones externas
    // ------------------------------------------------------------------------

    /// @notice Establece o actualiza la dirección del contrato JoyfeGame autorizado para gestionar entradas.
    /// @dev Restringido al propietario del contrato. Revierte si `_newGameContract` es la dirección cero.
    /// @param _newGameContract Dirección del contrato JoyfeGame.
    function setGameContract(address _newGameContract) external onlyOwner {
        _requireNonZeroAddress(_newGameContract);

        address previousGameContract = gameContract;
        gameContract = _newGameContract;

        emit GameContractUpdated(previousGameContract, _newGameContract);
    }

    /// @notice Marca una dirección como Allowed para que pueda registrarse y participar en JoyfeGame.
    /// @dev Restringido a `onlyOwnerOrGame`. Revierte si la cuenta está en estado Banned o ya está en Allowed.
    /// @param _account Dirección a permitir.
    function allowAddress(address _account) external onlyOwnerOrGame {
        _requireNonZeroAddress(_account);

        Status currentStatus = _statuses[_account];
        if (currentStatus == Status.Banned) {
            revert JoyfeWhitelist__AddressIsBanned(_account);
        }
        if (currentStatus == Status.Allowed) {
            revert JoyfeWhitelist__AlreadyAllowed(_account);
        }

        _statuses[_account] = Status.Allowed;

        emit AddressAllowed(_account, msg.sender);
    }

    /// @notice Marca una dirección como Banned, revocando su capacidad para participar en JoyfeGame.
    /// @dev Restringido a `onlyOwnerOrGame`. Revierte si la cuenta ya está en estado Banned.
    /// @param _account Dirección a banear.
    function banAddress(address _account) external onlyOwnerOrGame {
        _requireNonZeroAddress(_account);

        if (_statuses[_account] == Status.Banned) {
            revert JoyfeWhitelist__AlreadyBanned(_account);
        }

        _statuses[_account] = Status.Banned;

        emit AddressBanned(_account, msg.sender);
    }

    /// @notice Elimina explícitamente el estado Banned de una dirección.
    /// @dev Restringido estrictamente a `onlyOwner`. Cambia el estado de Banned a Unregistered
    ///      para que la dirección pueda volver a permitirse después mediante `allowAddress` si se desea.
    /// @param _account Dirección baneada a desbanear.
    function unbanAddress(address _account) external onlyOwner {
        _requireNonZeroAddress(_account);

        if (_statuses[_account] != Status.Banned) {
            revert JoyfeWhitelist__NotBanned(_account);
        }

        _statuses[_account] = Status.Unregistered;

        emit AddressUnbanned(_account, msg.sender);
    }

    /// @notice Comprueba si una dirección tiene actualmente el estado Allowed.
    /// @param _account Dirección a consultar.
    /// @return Verdadero si `_account` tiene estado Allowed, falso en caso contrario.
    function isAllowed(address _account) external view returns (bool) {
        return _statuses[_account] == Status.Allowed;
    }

    /// @notice Comprueba si una dirección tiene actualmente el estado Banned.
    /// @param _account Dirección a consultar.
    /// @return Verdadero si `_account` tiene estado Banned, falso en caso contrario.
    function isBanned(address _account) external view returns (bool) {
        return _statuses[_account] == Status.Banned;
    }

    /// @notice Devuelve el valor enum de estado en la lista blanca para una dirección.
    /// @param _account Dirección a consultar.
    /// @return Valor del enum `Status` asociado a `_account`.
    function getStatus(address _account) external view returns (Status) {
        return _statuses[_account];
    }

    // ------------------------------------------------------------------------
    // Funciones privadas
    // ------------------------------------------------------------------------

    /// @notice Valida que una dirección no sea la dirección cero.
    /// @dev Revierte con `JoyfeWhitelist__ZeroAddress` cuando `_account` es `address(0)`.
    /// @param _account Dirección a validar.
    function _requireNonZeroAddress(address _account) private pure {
        if (_account == address(0)) {
            revert JoyfeWhitelist__ZeroAddress();
        }
    }
}
