// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IProfileRegistry
 * @dev Interface for the main profile registry contract
 * @author W3RK Team
 */
interface IProfileRegistry {
    // Events
    event ProfileCreated(address indexed user, uint256 indexed profileId, string ipfsHash);
    event ProfileUpdated(address indexed user, uint256 indexed profileId, string newIpfsHash);
    event SkillAdded(address indexed user, string skill, uint8 level);
    event SkillUpdated(address indexed user, string skill, uint8 oldLevel, uint8 newLevel);
    event ReputationUpdated(address indexed user, uint256 oldScore, uint256 newScore);

    // Structs
    struct Profile {
        uint256 profileId;
        address owner;
        string name;
        string email;
        string ipfsHash;
        uint256 createdAt;
        uint256 updatedAt;
        uint256 reputationScore;
        bool isActive;
    }

    struct Skill {
        string name;
        uint8 level; // 1-100
        bool isVerified;
        uint256 addedAt;
        address[] verifiedBy;
    }

    // Functions
    function createProfile(
        string memory _name,
        string memory _email,
        string memory _ipfsHash
    ) external returns (uint256);

    function updateProfile(
        uint256 _profileId,
        string memory _name,
        string memory _email,
        string memory _ipfsHash
    ) external;

    function addSkill(string memory _skillName, uint8 _level) external;
    function updateSkill(string memory _skillName, uint8 _newLevel) external;
    function verifySkill(address _user, string memory _skillName) external;

    function getProfile(address _user) external view returns (Profile memory);
    function getUserSkills(address _user) external view returns (string[] memory);
    function getSkillDetail(address _user, string memory _skillName) 
        external view returns (Skill memory);

    function updateReputation(address _user, uint256 _newScore) external;
    function isRegistered(address _user) external view returns (bool);
}