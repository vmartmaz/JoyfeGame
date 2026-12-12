// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

// ============================================================================
// Errores
// ============================================================================

/// @notice Se lanza cuando una cuenta distinta al contrato del juego autorizado intenta acuñar tokens.
/// @param caller Dirección no autorizada que intentó realizar la llamada.
error JoyfeToken__NotGameContract(address caller);

/// @notice Se lanza cuando se proporciona la dirección cero donde se requiere una dirección válida.
error JoyfeToken__ZeroAddress();

/// @notice Se lanza cuando se solicita acuñar una cantidad igual a cero.
error JoyfeToken__ZeroAmount();

// ============================================================================
// Contrato
// ============================================================================

/**
 * @title JoyfeToken
 * @author vmartmaz
 * @notice Token de utilidad ERC-20 (JOY) utilizado dentro del ecosistema JoyfeGame.
 * @dev Hereda de OpenZeppelin ERC20 (18 decimales por defecto) y Ownable.
 *      Solo la dirección configurada en `gameContract` está autorizada para acuñar nuevos tokens.
 */
contract JoyfeToken is ERC20, Ownable {
    // ========================================================================
    // Variables de estado
    // ========================================================================

    /// @notice Dirección del contrato JoyfeGame autorizado para acuñar tokens JOY.
    address public gameContract;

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

    /// @notice Se emite cuando se acuñan nuevos tokens JOY para un destinatario.
    /// @param to Dirección que recibe los tokens recién acuñados.
    /// @param amount Cantidad de tokens JOY acuñados (en wei, 18 decimales).
    event TokensMinted(address indexed to, uint256 amount);

    // ========================================================================
    // Modificadores
    // ========================================================================

    /// @notice Restringe la ejecución estrictamente al `gameContract` configurado.
    /// @dev Revierte con `JoyfeToken__NotGameContract` si lo llama cualquier otra dirección.
    modifier onlyGame() {
        if (msg.sender != gameContract) {
            revert JoyfeToken__NotGameContract(msg.sender);
        }
        _;
    }

    // ========================================================================
    // Funciones
    // ========================================================================

    // ------------------------------------------------------------------------
    // Constructor
    // ------------------------------------------------------------------------

    /// @notice Despliega el contrato JoyfeToken con nombre "JoyfeToken", símbolo "JOY" y 18 decimales.
    /// @dev Establece a la cuenta que despliega (`msg.sender`) como propietaria inicial del contrato.
    constructor() ERC20("JoyfeToken", "JOY") Ownable(msg.sender) {}

    // ------------------------------------------------------------------------
    // Funciones externas
    // ------------------------------------------------------------------------

    /// @notice Establece o actualiza la dirección del contrato JoyfeGame autorizado para acuñar tokens.
    /// @dev Restringido al propietario del contrato. Revierte si `_newGameContract` es la dirección cero.
    /// @param _newGameContract Dirección del contrato JoyfeGame.
    function setGameContract(address _newGameContract) external onlyOwner {
        _requireNonZeroAddress(_newGameContract);

        address previousGameContract = gameContract;
        gameContract = _newGameContract;

        emit GameContractUpdated(previousGameContract, _newGameContract);
    }

    /// @notice Acuña tokens JOY para un destinatario especificado.
    /// @dev Restringido al `gameContract` autorizado mediante `onlyGame`.
    /// @param _to Dirección destinataria que recibirá los tokens acuñados.
    /// @param _amount Cantidad de tokens JOY a acuñar (18 decimales).
    function mint(address _to, uint256 _amount) external onlyGame {
        _requireNonZeroAddress(_to);
        if (_amount == 0) {
            revert JoyfeToken__ZeroAmount();
        }

        _mint(_to, _amount);

        emit TokensMinted(_to, _amount);
    }

    // ------------------------------------------------------------------------
    // Funciones privadas
    // ------------------------------------------------------------------------

    /// @notice Valida que una dirección no sea la dirección cero.
    /// @dev Revierte con `JoyfeToken__ZeroAddress` cuando `_account` es `address(0)`.
    /// @param _account Dirección a validar.
    function _requireNonZeroAddress(address _account) private pure {
        if (_account == address(0)) {
            revert JoyfeToken__ZeroAddress();
        }
    }
}
