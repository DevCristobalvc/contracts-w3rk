// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721URIStorage.sol";
import "@openzeppelin/contracts/token/ERC721/extensions/ERC721Enumerable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "../interfaces/IProfileRegistry.sol";
import "../interfaces/ICVRegistry.sol";
import "../interfaces/ISkillsValidation.sol";
import "../interfaces/INetworkConnections.sol";
import "../libraries/W3rkUtils.sol";

/**
 * @title AchievementNFTs
 * @dev NFT contract for W3RK platform achievements and gamification
 * @author W3RK Team
 */
contract AchievementNFTs is 
    ERC721, 
    ERC721URIStorage, 
    ERC721Enumerable, 
    Ownable, 
    ReentrancyGuard, 
    Pausable 
{
    using W3rkUtils for string;

    // Contract references
    IProfileRegistry public immutable profileRegistry;
    ICVRegistry public immutable cvRegistry;
    ISkillsValidation public immutable skillsValidation;
    INetworkConnections public immutable networkConnections;

    // NFT tracking
    uint256 private _tokenIdCounter;
    
    // Achievement types
    enum AchievementType {
        ProfileCreation,      // First profile created
        FirstCV,             // First CV published
        SkillMaster,         // 10+ verified skills
        NetworkBuilder,      // 50+ connections
        Influencer,          // 100+ connections
        Validator,           // Became a skill validator
        Endorser,            // Gave 25+ endorsements
        Popular,             // Received 50+ endorsements
        Veteran,             // 1 year on platform
        Pioneer              // Early adopter (first 1000 users)
    }

    // Achievement metadata
    struct Achievement {
        uint256 tokenId;
        AchievementType achievementType;
        address recipient;
        uint256 earnedAt;
        string metadataUri;
        bool isActive;
        uint256 milestone; // For progressive achievements
    }

    // Mappings
    mapping(uint256 => Achievement) public achievements;
    mapping(address => mapping(AchievementType => bool)) public hasAchievement;
    mapping(address => mapping(AchievementType => uint256)) public achievementTokenId;
    mapping(address => uint256[]) public userAchievements;
    mapping(AchievementType => string) public achievementMetadata;
    mapping(AchievementType => uint256) public totalEarned;

    // Achievement criteria tracking
    mapping(address => uint256) public userRegistrationTime;
    uint256 public constant VETERAN_THRESHOLD = 365 days;
    uint256 public constant PIONEER_LIMIT = 1000;
    uint256 public totalUsers;

    // Events
    event AchievementEarned(
        address indexed user,
        uint256 indexed tokenId,
        AchievementType achievementType,
        uint256 milestone
    );
    event AchievementRevoked(
        address indexed user,
        uint256 indexed tokenId,
        AchievementType achievementType
    );
    event AchievementMetadataUpdated(
        AchievementType achievementType,
        string newMetadata
    );

    constructor(
        address _profileRegistry,
        address _cvRegistry,
        address _skillsValidation,
        address _networkConnections
    ) ERC721("W3RK Achievement NFTs", "W3RK-ACH") Ownable(msg.sender) {
        require(W3rkUtils.isValidAddress(_profileRegistry), "Invalid ProfileRegistry");
        require(W3rkUtils.isValidAddress(_cvRegistry), "Invalid CVRegistry");
        require(W3rkUtils.isValidAddress(_skillsValidation), "Invalid SkillsValidation");
        require(W3rkUtils.isValidAddress(_networkConnections), "Invalid NetworkConnections");

        profileRegistry = IProfileRegistry(_profileRegistry);
        cvRegistry = ICVRegistry(_cvRegistry);
        skillsValidation = ISkillsValidation(_skillsValidation);
        networkConnections = INetworkConnections(_networkConnections);

        _tokenIdCounter = 1;
        
        // Initialize achievement metadata
        _initializeAchievementMetadata();
    }

    /**
     * @dev Check and mint achievements for a user
     */
    function checkAndMintAchievements(address _user) 
        external nonReentrant whenNotPaused {
        require(profileRegistry.isRegistered(_user), "User not registered");
        
        // Check all possible achievements
        _checkProfileCreationAchievement(_user);
        _checkFirstCVAchievement(_user);
        _checkSkillMasterAchievement(_user);
        _checkNetworkBuilderAchievement(_user);
        _checkInfluencerAchievement(_user);
        _checkEndorserAchievement(_user);
        _checkPopularAchievement(_user);
        _checkVeteranAchievement(_user);
        _checkPioneerAchievement(_user);
    }

    /**
     * @dev Mint achievement NFT (internal)
     */
    function _mintAchievement(
        address _user,
        AchievementType _type,
        uint256 _milestone
    ) internal {
        require(!hasAchievement[_user][_type], "Achievement already earned");

        uint256 tokenId = _tokenIdCounter++;
        
        // Create achievement record
        Achievement memory newAchievement = Achievement({
            tokenId: tokenId,
            achievementType: _type,
            recipient: _user,
            earnedAt: block.timestamp,
            metadataUri: achievementMetadata[_type],
            isActive: true,
            milestone: _milestone
        });

        achievements[tokenId] = newAchievement;
        hasAchievement[_user][_type] = true;
        achievementTokenId[_user][_type] = tokenId;
        userAchievements[_user].push(tokenId);
        totalEarned[_type]++;

        // Mint NFT
        _safeMint(_user, tokenId);
        _setTokenURI(tokenId, achievementMetadata[_type]);

        emit AchievementEarned(_user, tokenId, _type, _milestone);
    }

    /**
     * @dev Check profile creation achievement
     */
    function _checkProfileCreationAchievement(address _user) internal {
        if (profileRegistry.isRegistered(_user) && 
            !hasAchievement[_user][AchievementType.ProfileCreation]) {
            
            // Track registration time for veteran achievement
            if (userRegistrationTime[_user] == 0) {
                userRegistrationTime[_user] = block.timestamp;
                totalUsers++;
            }
            
            _mintAchievement(_user, AchievementType.ProfileCreation, 1);
        }
    }

    /**
     * @dev Check first CV achievement
     */
    function _checkFirstCVAchievement(address _user) internal {
        try cvRegistry.getCurrentCV(_user) returns (string memory) {
            if (!hasAchievement[_user][AchievementType.FirstCV]) {
                _mintAchievement(_user, AchievementType.FirstCV, 1);
            }
        } catch {
            // User has no CV yet
        }
    }

    /**
     * @dev Check skill master achievement (10+ verified skills)
     */
    function _checkSkillMasterAchievement(address _user) internal {
        try skillsValidation.getUserActiveCertifications(_user) returns (
            ISkillsValidation.Certification[] memory certs
        ) {
            if (certs.length >= 10 && !hasAchievement[_user][AchievementType.SkillMaster]) {
                _mintAchievement(_user, AchievementType.SkillMaster, certs.length);
            }
        } catch {
            // Error getting certifications
        }
    }

    /**
     * @dev Check network builder achievement (50+ connections)
     */
    function _checkNetworkBuilderAchievement(address _user) internal {
        uint256 connections = networkConnections.getConnectionCount(_user);
        if (connections >= 50 && !hasAchievement[_user][AchievementType.NetworkBuilder]) {
            _mintAchievement(_user, AchievementType.NetworkBuilder, connections);
        }
    }

    /**
     * @dev Check influencer achievement (100+ connections)
     */
    function _checkInfluencerAchievement(address _user) internal {
        uint256 connections = networkConnections.getConnectionCount(_user);
        if (connections >= 100 && !hasAchievement[_user][AchievementType.Influencer]) {
            _mintAchievement(_user, AchievementType.Influencer, connections);
        }
    }

    /**
     * @dev Check endorser achievement (25+ endorsements given)
     */
    function _checkEndorserAchievement(address _user) internal {
        // This would require tracking endorsements given (not implemented in NetworkConnections)
        // For now, we'll use a placeholder logic
    }

    /**
     * @dev Check popular achievement (50+ endorsements received)
     */
    function _checkPopularAchievement(address _user) internal {
        try networkConnections.getUserEndorsements(_user) returns (
            INetworkConnections.Endorsement[] memory endorsements
        ) {
            if (endorsements.length >= 50 && 
                !hasAchievement[_user][AchievementType.Popular]) {
                _mintAchievement(_user, AchievementType.Popular, endorsements.length);
            }
        } catch {
            // Error getting endorsements
        }
    }

    /**
     * @dev Check veteran achievement (1 year on platform)
     */
    function _checkVeteranAchievement(address _user) internal {
        if (userRegistrationTime[_user] != 0 &&
            block.timestamp >= userRegistrationTime[_user] + VETERAN_THRESHOLD &&
            !hasAchievement[_user][AchievementType.Veteran]) {
            
            uint256 daysSince = (block.timestamp - userRegistrationTime[_user]) / 1 days;
            _mintAchievement(_user, AchievementType.Veteran, daysSince);
        }
    }

    /**
     * @dev Check pioneer achievement (first 1000 users)
     */
    function _checkPioneerAchievement(address _user) internal {
        if (totalUsers <= PIONEER_LIMIT && 
            userRegistrationTime[_user] != 0 &&
            !hasAchievement[_user][AchievementType.Pioneer]) {
            _mintAchievement(_user, AchievementType.Pioneer, totalUsers);
        }
    }

    /**
     * @dev Manual achievement minting (admin only)
     */
    function mintAchievement(
        address _user,
        AchievementType _type,
        uint256 _milestone
    ) external onlyOwner {
        _mintAchievement(_user, _type, _milestone);
    }

    /**
     * @dev Revoke achievement (admin only)
     */
    function revokeAchievement(address _user, AchievementType _type) 
        external onlyOwner {
        require(hasAchievement[_user][_type], "Achievement not owned");
        
        uint256 tokenId = achievementTokenId[_user][_type];
        
        // Deactivate achievement
        achievements[tokenId].isActive = false;
        hasAchievement[_user][_type] = false;
        totalEarned[_type]--;
        
        // Burn NFT
        _burn(tokenId);

        emit AchievementRevoked(_user, tokenId, _type);
    }

    /**
     * @dev Update achievement metadata URI (admin only)
     */
    function updateAchievementMetadata(
        AchievementType _type,
        string memory _newMetadata
    ) external onlyOwner {
        achievementMetadata[_type] = _newMetadata;
        emit AchievementMetadataUpdated(_type, _newMetadata);
    }

    /**
     * @dev Get user's achievements
     */
    function getUserAchievements(address _user) 
        external view returns (Achievement[] memory) {
        uint256[] memory tokenIds = userAchievements[_user];
        Achievement[] memory userAchs = new Achievement[](tokenIds.length);
        
        for (uint i = 0; i < tokenIds.length; i++) {
            userAchs[i] = achievements[tokenIds[i]];
        }
        
        return userAchs;
    }

    /**
     * @dev Get achievement by token ID
     */
    function getAchievement(uint256 _tokenId) 
        external view returns (Achievement memory) {
        require(_ownerOf(_tokenId) != address(0), "Token does not exist");
        return achievements[_tokenId];
    }

    /**
     * @dev Get total achievements earned by type
     */
    function getAchievementStats() 
        external view returns (uint256[] memory) {
        uint256[] memory stats = new uint256[](uint256(AchievementType.Pioneer) + 1);
        
        for (uint i = 0; i <= uint256(AchievementType.Pioneer); i++) {
            stats[i] = totalEarned[AchievementType(i)];
        }
        
        return stats;
    }

    /**
     * @dev Initialize achievement metadata URIs
     */
    function _initializeAchievementMetadata() internal {
        achievementMetadata[AchievementType.ProfileCreation] = "ipfs://QmProfileCreation/metadata.json";
        achievementMetadata[AchievementType.FirstCV] = "ipfs://QmFirstCV/metadata.json";
        achievementMetadata[AchievementType.SkillMaster] = "ipfs://QmSkillMaster/metadata.json";
        achievementMetadata[AchievementType.NetworkBuilder] = "ipfs://QmNetworkBuilder/metadata.json";
        achievementMetadata[AchievementType.Influencer] = "ipfs://QmInfluencer/metadata.json";
        achievementMetadata[AchievementType.Validator] = "ipfs://QmValidator/metadata.json";
        achievementMetadata[AchievementType.Endorser] = "ipfs://QmEndorser/metadata.json";
        achievementMetadata[AchievementType.Popular] = "ipfs://QmPopular/metadata.json";
        achievementMetadata[AchievementType.Veteran] = "ipfs://QmVeteran/metadata.json";
        achievementMetadata[AchievementType.Pioneer] = "ipfs://QmPioneer/metadata.json";
    }

    // Override required functions
    function tokenURI(uint256 tokenId) 
        public view override(ERC721, ERC721URIStorage) returns (string memory) {
        return super.tokenURI(tokenId);
    }

    function supportsInterface(bytes4 interfaceId) 
        public view override(ERC721, ERC721Enumerable, ERC721URIStorage) 
        returns (bool) {
        return super.supportsInterface(interfaceId);
    }

    function _update(address to, uint256 tokenId, address auth)
        internal override(ERC721, ERC721Enumerable) returns (address) {
        return super._update(to, tokenId, auth);
    }

    function _increaseBalance(address account, uint128 value)
        internal override(ERC721, ERC721Enumerable) {
        super._increaseBalance(account, value);
    }

    // Admin functions
    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    // Batch achievement checking (gas optimization)
    function batchCheckAchievements(address[] memory _users) 
        external onlyOwner {
        for (uint i = 0; i < _users.length; i++) {
            if (profileRegistry.isRegistered(_users[i])) {
                this.checkAndMintAchievements(_users[i]);
            }
        }
    }
}