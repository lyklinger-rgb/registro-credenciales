// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title RegistroCredenciales
/// @author Lyryel Klinger R. (Duoc UC, BCY0010 Fundamentos de Blockchain, EFT)

contract RegistroCredenciales {

    /// quien despliega el contrato.
    address public owner;

    /// Emisores autorizados por el contrato
    mapping(address => bool) public emisores;

    /// Cuenta del oráculo que informa la vigencia,según la fuente oficial.
    address public oraculo;

    /// no contiene datos persinales: solo direcciones públicas y el hash.
    struct Credencial {
        address titular;            // cuenta (wallet)
        address emisor;             // cuenta que emitió
        string  tipo;               
        bytes32 hashDocumento;      // keccak256 del documento 
        uint64  emitidaEn;          // fecha de emisión
        uint64  venceEn;            // fecha de vencimiento (0 = no vence)
        bool    revocada;           // true si el emisor la revocó
        bool    vigenteSegunOraculo;// informe del oráculo (o sea la fuente oficial.)
    }

    /// Todas las credenciales segun el id.
    Credencial[] private credenciales;

    /// vista "mis credenciales".
    mapping(address => uint256[]) private idsPorTitular;

    // ---------------------------------------------------------------------

    event EmisorAgregado(address indexed emisor);
    event EmisorQuitado(address indexed emisor);
    event OraculoActualizado(address indexed oraculo);
    event CredencialEmitida(uint256 indexed id, address indexed titular, address indexed emisor, string tipo, bytes32 hashDocumento);
    event CredencialRevocada(uint256 indexed id, address indexed emisor);
    event VigenciaActualizada(uint256 indexed id, bool vigente);

    // ---------------------------------------------------------------------

    modifier soloOwner() {
        require(msg.sender == owner, "Solo el consorcio (owner)");
        _;
    }

    modifier soloEmisor() {
        require(emisores[msg.sender], "Solo un emisor autorizado");
        _;
    }

    modifier soloOraculo() {
        require(msg.sender == oraculo, "Solo el oraculo");
        _;
    }

    modifier existe(uint256 id) {
        require(id < credenciales.length, "La credencial no existe");
        _;
    }

    /// se genera firma de la transacción con su llave privada) queda como owner.
       
    constructor() {
        owner = msg.sender;
    }

    // ---------------------------------------------------------------------

    /// Autoriza a solo el owner.
    function agregarEmisor(address emisor) external soloOwner {
        require(emisor != address(0), "Direccion invalida");
        emisores[emisor] = true;
        emit EmisorAgregado(emisor);
    }

    /// Quita la autorización a Solo el owner,pero Las credenciales ya emitidas siguen existiendo.
       
    function quitarEmisor(address emisor) external soloOwner {
        emisores[emisor] = false;
        emit EmisorQuitado(emisor);
    }

    /// Define la cuenta del oráculo. Solo el owner.
    function setOraculo(address nuevoOraculo) external soloOwner {
        require(nuevoOraculo != address(0), "Direccion invalida");
        oraculo = nuevoOraculo;
        emit OraculoActualizado(nuevoOraculo);
    }

    // ---------------------------------------------------------------------

    /// identificador de la nueva credencial
    function emitirCredencial(
        address titular,
        string calldata tipo,
        bytes32 hashDocumento,
        uint64 venceEn
    ) external soloEmisor returns (uint256 id) {
        require(titular != address(0), "Titular invalido");
        require(hashDocumento != bytes32(0), "Hash vacio");
        require(venceEn == 0 || venceEn > block.timestamp, "Vencimiento en el pasado");

        id = credenciales.length;
        credenciales.push(Credencial({
            titular: titular,
            emisor: msg.sender,
            tipo: tipo,
            hashDocumento: hashDocumento,
            emitidaEn: uint64(block.timestamp),
            venceEn: venceEn,
            revocada: false,

            vigenteSegunOraculo: true
        }));
        idsPorTitular[titular].push(id);

        emit CredencialEmitida(id, titular, msg.sender, tipo, hashDocumento);
    }

    /// @notice Revoca una credencial. Solo el emisor que la creó pero queda marcada como revocada.
   
    function revocarCredencial(uint256 id) external existe(id) {
        Credencial storage c = credenciales[id];
        require(msg.sender == c.emisor, "Solo el emisor que la creo");
        require(!c.revocada, "Ya estaba revocada");
        c.revocada = true;
        emit CredencialRevocada(id, msg.sender);
    }

    // ---------------------------------------------------------------------

    function actualizarVigencia(uint256 id, bool vigente) external soloOraculo existe(id) {
        credenciales[id].vigenteSegunOraculo = vigente;
        emit VigenciaActualizada(id, vigente);
    }

    // ---------------------------------------------------------------------

    /// Verifica si el hash coincide, si no sera revocada

    function verificarCredencial(uint256 id, bytes32 hashDocumento) external view returns (bool) {
        if (id >= credenciales.length) return false;
        Credencial storage c = credenciales[id];
        if (c.hashDocumento != hashDocumento) return false;
        if (c.revocada) return false;
        if (c.venceEn != 0 && block.timestamp > c.venceEn) return false;
        if (!c.vigenteSegunOraculo) return false;
        return true;
    }

    function credencialesDe(address titular) external view returns (uint256[] memory) {
        return idsPorTitular[titular];
    }

    function obtenerCredencial(uint256 id) external view existe(id) returns (Credencial memory) {
        return credenciales[id];
    }

    function totalCredenciales() external view returns (uint256) {
        return credenciales.length;
    }

}
