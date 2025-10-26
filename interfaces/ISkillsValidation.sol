// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title ISkillsValidation
 * @dev Interface for skills validation and certification
 * @author W3RK Team
 */
interface ISkillsValidation {
    // Events
    event SkillCertified(
        address indexed user,
        string skillName,
        uint8 level,
        address certifier,
        uint256 timestamp
    );
    event CertificationRevoked(
        address indexed user,
        string skillName,
        address revoker,
        uint256 timestamp
    );
    event ValidatorAdded(address indexed validator, string[] specializations);
    event ValidatorRemoved(address indexed validator);

    // Structs
    struct Certification {
        string skillName;
        uint8 level;
        address certifier;
        uint256 certifiedAt;
        bool isActive;
        string evidence; // IPFS hash de evidencia
    }

    struct Validator {
        bool isActive;
        string[] specializations;
        uint256 certificationsIssued;
        uint256 reputationScore;
    }

    // Functions
    function addValidator(
        address _validator,
        string[] memory _specializations
    ) external;

    function removeValidator(address _validator) external;

    function certifySkill(
        address _user,
        string memory _skillName,
        uint8 _level,
        string memory _evidence
    ) external;

    function revokeSkillCertification(
        address _user,
        string memory _skillName
    ) external;

    function getUserCertifications(address _user) 
        external view returns (Certification[] memory);

    function isValidValidator(address _validator, string memory _skillName) 
        external view returns (bool);

    function getValidatorInfo(address _validator) 
        external view returns (Validator memory);
}