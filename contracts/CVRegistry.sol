// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "../interfaces/ICVRegistry.sol";
import "../interfaces/IProfileRegistry.sol";
import "../libraries/W3rkUtils.sol";

/**
 * @title CVRegistry
 * @dev Contract for managing CVs with IPFS integration and blockchain verification
 * @author W3RK Team
 */
contract CVRegistry is ICVRegistry, Ownable, ReentrancyGuard, Pausable {
    using W3rkUtils for string;

    // State variables
    IProfileRegistry public immutable profileRegistry;
    
    // Nested mapping: user => version => CVRecord
    mapping(address => mapping(uint256 => CVRecord)) private cvRecords;
    mapping(address => CVMetadata) private cvMetadata;
    mapping(address => uint256) public userCVVersions;
    mapping(address => uint256) public userCurrentVersion;
    
    // Global CV tracking
    mapping(string => bool) public cidExists;
    mapping(bytes32 => string) public hashToCid;
    
    // Verification tracking
    mapping(address => bool) public authorizedVerifiers;
    uint256 public constant MAX_VERIFICATIONS_PER_CV = 10;

    // Events extension from interface
    event CVMetadataUpdated(
        address indexed user,
        string name,
        string title,
        uint256 experienceYears
    );

    modifier onlyRegisteredUser() {
        require(profileRegistry.isRegistered(msg.sender), 
                "CVRegistry: User not registered in ProfileRegistry");
        _;
    }

    modifier onlyAuthorizedVerifier() {
        require(authorizedVerifiers[msg.sender] || msg.sender == owner(), 
                "CVRegistry: Not authorized verifier");
        _;
    }

    modifier validCID(string memory _cid) {
        require(_cid.isValidCID(), "CVRegistry: Invalid IPFS CID format");
        _;
    }

    constructor(address _profileRegistryAddress) Ownable(msg.sender) {
        require(W3rkUtils.isValidAddress(_profileRegistryAddress), 
                "CVRegistry: Invalid ProfileRegistry address");
        profileRegistry = IProfileRegistry(_profileRegistryAddress);
        authorizedVerifiers[msg.sender] = true;
    }

    /**
     * @dev Publish a new CV to IPFS and register on blockchain
     */
    function publishCV(
        string memory _cid,
        bytes32 _contentHash,
        CVMetadata memory _metadata
    ) external onlyRegisteredUser validCID(_cid) nonReentrant whenNotPaused {
        require(!cidExists[_cid], "CVRegistry: CID already exists");
        require(_contentHash != bytes32(0), "CVRegistry: Invalid content hash");
        require(bytes(_metadata.name).length > 0, "CVRegistry: Name cannot be empty");
        require(bytes(_metadata.title).length > 0, "CVRegistry: Title cannot be empty");

        // Update version
        userCVVersions[msg.sender]++;
        uint256 newVersion = userCVVersions[msg.sender];

        // Create new CV record
        CVRecord storage newRecord = cvRecords[msg.sender][newVersion];
        newRecord.cid = _cid;
        newRecord.contentHash = _contentHash;
        newRecord.timestamp = block.timestamp;
        newRecord.version = newVersion;
        newRecord.isActive = true;

        // Deactivate previous version
        if (newVersion > 1) {
            uint256 previousVersion = userCurrentVersion[msg.sender];
            cvRecords[msg.sender][previousVersion].isActive = false;
        }

        // Update current version
        userCurrentVersion[msg.sender] = newVersion;

        // Update metadata
        cvMetadata[msg.sender] = _metadata;

        // Global tracking
        cidExists[_cid] = true;
        hashToCid[_contentHash] = _cid;

        emit CVPublished(msg.sender, _cid, _contentHash, block.timestamp);
        emit CVMetadataUpdated(
            msg.sender, 
            _metadata.name, 
            _metadata.title, 
            _metadata.experienceYears
        );
    }

    /**
     * @dev Update existing CV with new version
     */
    function updateCV(
        string memory _newCid,
        bytes32 _newContentHash,
        CVMetadata memory _metadata
    ) external onlyRegisteredUser validCID(_newCid) nonReentrant whenNotPaused {
        require(userCVVersions[msg.sender] > 0, "CVRegistry: No CV to update");
        require(!cidExists[_newCid], "CVRegistry: New CID already exists");
        require(_newContentHash != bytes32(0), "CVRegistry: Invalid content hash");

        uint256 currentVersion = userCurrentVersion[msg.sender];
        string memory oldCid = cvRecords[msg.sender][currentVersion].cid;

        // Use publishCV logic for updates
        publishCV(_newCid, _newContentHash, _metadata);

        emit CVUpdated(msg.sender, oldCid, _newCid, block.timestamp);
    }

    /**
     * @dev Verify a user's CV (only authorized verifiers)
     */
    function verifyCV(address _user, string memory _cid) 
        external onlyAuthorizedVerifier validCID(_cid) whenNotPaused {
        require(profileRegistry.isRegistered(_user), 
                "CVRegistry: User not registered");
        
        uint256 currentVersion = userCurrentVersion[_user];
        require(currentVersion > 0, "CVRegistry: User has no CV");
        
        CVRecord storage record = cvRecords[_user][currentVersion];
        require(W3rkUtils.compareStrings(record.cid, _cid), 
                "CVRegistry: CID doesn't match current CV");
        require(record.verifiers.length < MAX_VERIFICATIONS_PER_CV, 
                "CVRegistry: Max verifications reached");
        require(!record.hasVerified[msg.sender], 
                "CVRegistry: Already verified by this verifier");

        // Add verification
        record.verifiers.push(msg.sender);
        record.hasVerified[msg.sender] = true;

        emit CVVerified(_user, _cid, msg.sender);
    }

    /**
     * @dev Get CV record for specific version
     */
    function getCVRecord(address _user, uint256 _version) 
        external view returns (
            string memory cid,
            bytes32 contentHash,
            uint256 timestamp,
            uint256 version,
            bool isActive
        ) {
        require(_version > 0 && _version <= userCVVersions[_user], 
                "CVRegistry: Invalid version");
        
        CVRecord storage record = cvRecords[_user][_version];
        return (
            record.cid,
            record.contentHash,
            record.timestamp,
            record.version,
            record.isActive
        );
    }

    /**
     * @dev Get current active CV CID
     */
    function getCurrentCV(address _user) external view returns (string memory) {
        uint256 currentVersion = userCurrentVersion[_user];
        require(currentVersion > 0, "CVRegistry: User has no CV");
        
        return cvRecords[_user][currentVersion].cid;
    }

    /**
     * @dev Get all CV versions for a user
     */
    function getCVVersions(address _user) external view returns (uint256[] memory) {
        uint256 totalVersions = userCVVersions[_user];
        uint256[] memory versions = new uint256[](totalVersions);
        
        for (uint256 i = 1; i <= totalVersions; i++) {
            versions[i - 1] = i;
        }
        
        return versions;
    }

    /**
     * @dev Validate CV by checking CID and content hash match
     */
    function isValidCV(string memory _cid, bytes32 _contentHash) 
        external view returns (bool) {
        if (!cidExists[_cid]) {
            return false;
        }
        
        return W3rkUtils.compareStrings(hashToCid[_contentHash], _cid);
    }

    /**
     * @dev Get CV metadata for user
     */
    function getCVMetadata(address _user) external view returns (CVMetadata memory) {
        require(userCVVersions[_user] > 0, "CVRegistry: User has no CV");
        return cvMetadata[_user];
    }

    /**
     * @dev Get CV verifications info
     */
    function getCVVerifications(address _user, uint256 _version) 
        external view returns (address[] memory verifiers, uint256 verificationCount) {
        require(_version > 0 && _version <= userCVVersions[_user], 
                "CVRegistry: Invalid version");
        
        CVRecord storage record = cvRecords[_user][_version];
        return (record.verifiers, record.verifiers.length);
    }

    /**
     * @dev Check if CV is verified by specific verifier
     */
    function isVerifiedBy(address _user, uint256 _version, address _verifier) 
        external view returns (bool) {
        require(_version > 0 && _version <= userCVVersions[_user], 
                "CVRegistry: Invalid version");
        
        return cvRecords[_user][_version].hasVerified[_verifier];
    }

    /**
     * @dev Get CV by content hash
     */
    function getCVByCID(string memory _cid) 
        external view validCID(_cid) returns (
            address owner,
            bytes32 contentHash,
            uint256 timestamp,
            bool exists
        ) {
        if (!cidExists[_cid]) {
            return (address(0), bytes32(0), 0, false);
        }

        // Find the owner by iterating (expensive, consider adding reverse mapping)
        // For production, add cidToOwner mapping for O(1) lookup
        return (address(0), bytes32(0), 0, true); // Simplified for demo
    }

    // Admin functions
    function addAuthorizedVerifier(address _verifier) external onlyOwner {
        require(W3rkUtils.isValidAddress(_verifier), "CVRegistry: Invalid address");
        authorizedVerifiers[_verifier] = true;
    }

    function removeAuthorizedVerifier(address _verifier) external onlyOwner {
        authorizedVerifiers[_verifier] = false;
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    // View functions
    function getTotalCVs() external view returns (uint256 totalCVs, uint256 totalVersions) {
        // This would require additional tracking in production
        // Return placeholder values
        return (0, 0);
    }

    function isAuthorizedVerifier(address _verifier) external view returns (bool) {
        return authorizedVerifiers[_verifier];
    }

    function getProfileRegistryAddress() external view returns (address) {
        return address(profileRegistry);
    }
}