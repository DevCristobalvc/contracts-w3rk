// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "../interfaces/IProfileRegistry.sol";
import "../libraries/W3rkUtils.sol";

/**
 * @title ProfileRegistry
 * @dev Main contract for managing professional profiles in W3RK platform
 * @author W3RK Team
 */
contract ProfileRegistry is IProfileRegistry, Ownable, ReentrancyGuard, Pausable {
    using W3rkUtils for string;

    // State variables
    uint256 private _profileIdCounter;
    
    // Mappings
    mapping(address => Profile) public profiles;
    mapping(address => mapping(string => Skill)) public userSkills;
    mapping(address => string[]) public userSkillNames;
    mapping(address => bool) public isRegistered;
    mapping(uint256 => address) public profileIdToUser;

    // Authorized skill verifiers
    mapping(address => bool) public authorizedVerifiers;
    
    // Modifiers
    modifier onlyRegistered() {
        require(isRegistered[msg.sender], "ProfileRegistry: User not registered");
        _;
    }

    modifier onlyAuthorizedVerifier() {
        require(authorizedVerifiers[msg.sender] || msg.sender == owner(), 
                "ProfileRegistry: Not authorized verifier");
        _;
    }

    modifier validProfileOwner(uint256 _profileId) {
        require(profileIdToUser[_profileId] == msg.sender, 
                "ProfileRegistry: Not profile owner");
        _;
    }

    constructor() Ownable(msg.sender) {
        _profileIdCounter = 0;
        // Owner is initially an authorized verifier
        authorizedVerifiers[msg.sender] = true;
    }

    /**
     * @dev Create a new professional profile
     */
    function createProfile(
        string memory _name,
        string memory _email,
        string memory _ipfsHash
    ) external nonReentrant whenNotPaused returns (uint256) {
        require(!isRegistered[msg.sender], "ProfileRegistry: User already registered");
        require(bytes(_name).length > 0, "ProfileRegistry: Name cannot be empty");
        require(_email.isValidEmail(), "ProfileRegistry: Invalid email format");
        require(_ipfsHash.isValidCID(), "ProfileRegistry: Invalid IPFS CID");

        _profileIdCounter++;
        uint256 newProfileId = _profileIdCounter;

        Profile storage newProfile = profiles[msg.sender];
        newProfile.profileId = newProfileId;
        newProfile.owner = msg.sender;
        newProfile.name = _name;
        newProfile.email = _email;
        newProfile.ipfsHash = _ipfsHash;
        newProfile.createdAt = block.timestamp;
        newProfile.updatedAt = block.timestamp;
        newProfile.reputationScore = 0;
        newProfile.isActive = true;

        isRegistered[msg.sender] = true;
        profileIdToUser[newProfileId] = msg.sender;

        // Calculate initial reputation score
        _updateReputationScore(msg.sender);

        emit ProfileCreated(msg.sender, newProfileId, _ipfsHash);
        return newProfileId;
    }

    /**
     * @dev Update an existing profile
     */
    function updateProfile(
        uint256 _profileId,
        string memory _name,
        string memory _email,
        string memory _ipfsHash
    ) external onlyRegistered validProfileOwner(_profileId) whenNotPaused {
        require(bytes(_name).length > 0, "ProfileRegistry: Name cannot be empty");
        require(_email.isValidEmail(), "ProfileRegistry: Invalid email format");
        require(_ipfsHash.isValidCID(), "ProfileRegistry: Invalid IPFS CID");

        Profile storage profile = profiles[msg.sender];
        
        string memory oldIpfsHash = profile.ipfsHash;
        profile.name = _name;
        profile.email = _email;
        profile.ipfsHash = _ipfsHash;
        profile.updatedAt = block.timestamp;

        // Recalculate reputation score
        _updateReputationScore(msg.sender);

        emit ProfileUpdated(msg.sender, _profileId, _ipfsHash);
    }

    /**
     * @dev Add a new skill to user's profile
     */
    function addSkill(string memory _skillName, uint8 _level) 
        external onlyRegistered whenNotPaused {
        require(bytes(_skillName).length > 0, "ProfileRegistry: Skill name cannot be empty");
        require(W3rkUtils.isValidSkillLevel(_level), "ProfileRegistry: Invalid skill level");
        require(userSkills[msg.sender][_skillName].addedAt == 0, 
                "ProfileRegistry: Skill already exists");

        Skill storage newSkill = userSkills[msg.sender][_skillName];
        newSkill.name = _skillName;
        newSkill.level = _level;
        newSkill.isVerified = false;
        newSkill.addedAt = block.timestamp;

        userSkillNames[msg.sender].push(_skillName);

        // Update reputation score
        _updateReputationScore(msg.sender);

        emit SkillAdded(msg.sender, _skillName, _level);
    }

    /**
     * @dev Update an existing skill level
     */
    function updateSkill(string memory _skillName, uint8 _newLevel) 
        external onlyRegistered whenNotPaused {
        require(userSkills[msg.sender][_skillName].addedAt > 0, 
                "ProfileRegistry: Skill does not exist");
        require(W3rkUtils.isValidSkillLevel(_newLevel), "ProfileRegistry: Invalid skill level");

        Skill storage skill = userSkills[msg.sender][_skillName];
        uint8 oldLevel = skill.level;
        skill.level = _newLevel;

        // Update reputation score
        _updateReputationScore(msg.sender);

        emit SkillUpdated(msg.sender, _skillName, oldLevel, _newLevel);
    }

    /**
     * @dev Verify a user's skill (only authorized verifiers)
     */
    function verifySkill(address _user, string memory _skillName) 
        external onlyAuthorizedVerifier whenNotPaused {
        require(isRegistered[_user], "ProfileRegistry: User not registered");
        require(userSkills[_user][_skillName].addedAt > 0, 
                "ProfileRegistry: Skill does not exist");

        Skill storage skill = userSkills[_user][_skillName];
        
        // Check if already verified by this verifier
        for (uint i = 0; i < skill.verifiedBy.length; i++) {
            require(skill.verifiedBy[i] != msg.sender, 
                    "ProfileRegistry: Already verified by this verifier");
        }

        skill.verifiedBy.push(msg.sender);
        skill.isVerified = true;

        // Update reputation score
        _updateReputationScore(_user);
    }

    /**
     * @dev Get user's complete profile
     */
    function getProfile(address _user) external view returns (Profile memory) {
        require(isRegistered[_user], "ProfileRegistry: User not registered");
        return profiles[_user];
    }

    /**
     * @dev Get all skill names for a user
     */
    function getUserSkills(address _user) external view returns (string[] memory) {
        return userSkillNames[_user];
    }

    /**
     * @dev Get detailed skill information
     */
    function getSkillDetail(address _user, string memory _skillName) 
        external view returns (Skill memory) {
        require(userSkills[_user][_skillName].addedAt > 0, 
                "ProfileRegistry: Skill does not exist");
        return userSkills[_user][_skillName];
    }

    /**
     * @dev Update user's reputation score (only authorized)
     */
    function updateReputation(address _user, uint256 _newScore) 
        external onlyAuthorizedVerifier {
        require(isRegistered[_user], "ProfileRegistry: User not registered");
        
        uint256 oldScore = profiles[_user].reputationScore;
        profiles[_user].reputationScore = _newScore;

        emit ReputationUpdated(_user, oldScore, _newScore);
    }

    /**
     * @dev Internal function to calculate and update reputation score
     */
    function _updateReputationScore(address _user) internal {
        Profile storage profile = profiles[_user];
        
        // Calculate profile completeness
        bool hasName = bytes(profile.name).length > 0;
        bool hasEmail = bytes(profile.email).length > 0;
        bool hasCV = bytes(profile.ipfsHash).length > 0;
        bool hasConnections = false; // Will be updated by NetworkConnections contract
        
        uint256 verifiedSkillsCount = _getVerifiedSkillsCount(_user);
        uint256 totalSkills = userSkillNames[_user].length;

        uint256 completeness = W3rkUtils.calculateProfileCompleteness(
            hasName,
            hasEmail, 
            hasCV,
            totalSkills,
            hasConnections
        );

        uint256 oldScore = profile.reputationScore;
        uint256 newScore = W3rkUtils.calculateReputationScore(
            completeness,
            verifiedSkillsCount,
            0, // Network connections - will be updated by other contracts
            1  // CV versions - will be updated by CVRegistry
        );

        profile.reputationScore = newScore;

        if (oldScore != newScore) {
            emit ReputationUpdated(_user, oldScore, newScore);
        }
    }

    /**
     * @dev Get count of verified skills for a user
     */
    function _getVerifiedSkillsCount(address _user) internal view returns (uint256) {
        uint256 count = 0;
        string[] memory skills = userSkillNames[_user];
        
        for (uint i = 0; i < skills.length; i++) {
            if (userSkills[_user][skills[i]].isVerified) {
                count++;
            }
        }
        return count;
    }

    // Admin functions
    function addAuthorizedVerifier(address _verifier) external onlyOwner {
        require(W3rkUtils.isValidAddress(_verifier), "ProfileRegistry: Invalid address");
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
    function getTotalProfiles() external view returns (uint256) {
        return _profileIdCounter;
    }

    function isAuthorizedVerifier(address _verifier) external view returns (bool) {
        return authorizedVerifiers[_verifier];
    }
}