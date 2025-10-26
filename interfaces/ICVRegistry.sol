// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title ICVRegistry
 * @dev Interface for CV registry with IPFS integration
 * @author W3RK Team
 */
interface ICVRegistry {
    // Events
    event CVPublished(
        address indexed user,
        string indexed cid,
        bytes32 contentHash,
        uint256 timestamp
    );
    event CVUpdated(
        address indexed user,
        string oldCid,
        string newCid,
        uint256 timestamp
    );
    event CVVerified(address indexed user, string cid, address verifier);

    // Structs
    struct CVRecord {
        string cid;                 // IPFS Content Identifier
        bytes32 contentHash;        // Hash del contenido para verificación
        uint256 timestamp;          // Cuándo fue publicado
        uint256 version;            // Versión del CV
        bool isActive;              // Si es la versión activa
        address[] verifiers;        // Quiénes han verificado este CV
        mapping(address => bool) hasVerified;
    }

    struct CVMetadata {
        string name;
        string title;
        string[] skills;
        uint256 experienceYears;
        string location;
    }

    // Functions
    function publishCV(
        string memory _cid,
        bytes32 _contentHash,
        CVMetadata memory _metadata
    ) external;

    function updateCV(
        string memory _newCid,
        bytes32 _newContentHash,
        CVMetadata memory _metadata
    ) external;

    function verifyCV(address _user, string memory _cid) external;

    function getCVRecord(address _user, uint256 _version) 
        external view returns (
            string memory cid,
            bytes32 contentHash,
            uint256 timestamp,
            uint256 version,
            bool isActive
        );

    function getCurrentCV(address _user) external view returns (string memory);
    function getCVVersions(address _user) external view returns (uint256[] memory);
    function isValidCV(string memory _cid, bytes32 _contentHash) 
        external view returns (bool);
    
    function getCVMetadata(address _user) external view returns (CVMetadata memory);
}