// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "../interfaces/ISkillsValidation.sol";
import "../interfaces/IProfileRegistry.sol";
import "../libraries/W3rkUtils.sol";

/**
 * @title SkillsValidation
 * @dev Advanced skills validation and certification system for W3RK platform
 * @author W3RK Team
 */
contract SkillsValidation is ISkillsValidation, Ownable, ReentrancyGuard, Pausable {
    using W3rkUtils for string;

    // State variables
    IProfileRegistry public immutable profileRegistry;
    
    // Mappings
    mapping(address => Validator) public validators;
    mapping(address => Certification[]) public userCertifications;
    mapping(address => mapping(string => bool)) public hasCertification;
    mapping(string => address[]) public skillValidators; // skill => validators[]
    mapping(address => uint256) public validatorReputationScore;
    
    // Global tracking
    mapping(string => uint256) public skillCertificationCount;
    string[] public availableSkills;
    mapping(string => bool) public skillExists;
    
    // Constants
    uint256 public constant MIN_VALIDATOR_REPUTATION = 100;
    uint256 public constant MAX_CERTIFICATIONS_PER_SKILL = 5;
    uint8 public constant MAX_SKILL_LEVEL = 100;

    modifier onlyRegisteredUser() {
        require(profileRegistry.isRegistered(msg.sender), 
                "SkillsValidation: User not registered");
        _;
    }

    modifier onlyActiveValidator() {
        require(validators[msg.sender].isActive, 
                "SkillsValidation: Not an active validator");
        require(validatorReputationScore[msg.sender] >= MIN_VALIDATOR_REPUTATION,
                "SkillsValidation: Insufficient validator reputation");
        _;
    }

    modifier validSkillLevel(uint8 _level) {
        require(W3rkUtils.isValidSkillLevel(_level), 
                "SkillsValidation: Invalid skill level");
        _;
    }

    constructor(address _profileRegistryAddress) Ownable(msg.sender) {
        require(W3rkUtils.isValidAddress(_profileRegistryAddress), 
                "SkillsValidation: Invalid ProfileRegistry address");
        profileRegistry = IProfileRegistry(_profileRegistryAddress);
        
        // Initialize owner as first validator with all specializations
        string[] memory initialSpecs = new string[](10);
        initialSpecs[0] = "Blockchain";
        initialSpecs[1] = "Smart Contracts";
        initialSpecs[2] = "Web Development";
        initialSpecs[3] = "Mobile Development";
        initialSpecs[4] = "AI/ML";
        initialSpecs[5] = "DevOps";
        initialSpecs[6] = "Data Science";
        initialSpecs[7] = "UI/UX Design";
        initialSpecs[8] = "Product Management";
        initialSpecs[9] = "Marketing";
        
        validators[msg.sender] = Validator({
            isActive: true,
            specializations: initialSpecs,
            certificationsIssued: 0,
            reputationScore: 1000
        });
        
        validatorReputationScore[msg.sender] = 1000;
        
        // Add initial skills to available skills
        for (uint i = 0; i < initialSpecs.length; i++) {
            if (!skillExists[initialSpecs[i]]) {
                availableSkills.push(initialSpecs[i]);
                skillExists[initialSpecs[i]] = true;
            }
            skillValidators[initialSpecs[i]].push(msg.sender);
        }
    }

    /**
     * @dev Add a new validator with specific specializations
     */
    function addValidator(
        address _validator,
        string[] memory _specializations
    ) external onlyOwner {
        require(W3rkUtils.isValidAddress(_validator), 
                "SkillsValidation: Invalid validator address");
        require(_specializations.length > 0, 
                "SkillsValidation: Must have at least one specialization");
        require(!validators[_validator].isActive, 
                "SkillsValidation: Validator already exists");

        validators[_validator] = Validator({
            isActive: true,
            specializations: _specializations,
            certificationsIssued: 0,
            reputationScore: MIN_VALIDATOR_REPUTATION
        });

        validatorReputationScore[_validator] = MIN_VALIDATOR_REPUTATION;

        // Add validator to skill mappings and update available skills
        for (uint i = 0; i < _specializations.length; i++) {
            string memory skill = _specializations[i];
            
            if (!skillExists[skill]) {
                availableSkills.push(skill);
                skillExists[skill] = true;
            }
            
            skillValidators[skill].push(_validator);
        }

        emit ValidatorAdded(_validator, _specializations);
    }

    /**
     * @dev Remove a validator (only owner)
     */
    function removeValidator(address _validator) external onlyOwner {
        require(validators[_validator].isActive, 
                "SkillsValidation: Validator not active");

        validators[_validator].isActive = false;
        
        // Remove from skill validators (expensive operation, consider optimization)
        string[] memory specs = validators[_validator].specializations;
        for (uint i = 0; i < specs.length; i++) {
            _removeValidatorFromSkill(_validator, specs[i]);
        }

        emit ValidatorRemoved(_validator);
    }

    /**
     * @dev Certify a user's skill (only active validators)
     */
    function certifySkill(
        address _user,
        string memory _skillName,
        uint8 _level,
        string memory _evidence
    ) external onlyActiveValidator validSkillLevel(_level) nonReentrant whenNotPaused {
        require(profileRegistry.isRegistered(_user), 
                "SkillsValidation: User not registered");
        require(bytes(_skillName).length > 0, 
                "SkillsValidation: Skill name cannot be empty");
        require(isValidValidator(msg.sender, _skillName), 
                "SkillsValidation: Not authorized for this skill");
        require(!hasCertification[_user][_skillName] || 
                _canUpgradeCertification(_user, _skillName, _level),
                "SkillsValidation: User already has equal or higher certification");
        require(_evidence.isValidCID(), 
                "SkillsValidation: Invalid evidence IPFS CID");

        // Create new certification
        Certification memory newCert = Certification({
            skillName: _skillName,
            level: _level,
            certifier: msg.sender,
            certifiedAt: block.timestamp,
            isActive: true,
            evidence: _evidence
        });

        // Deactivate previous certification if exists
        if (hasCertification[_user][_skillName]) {
            _deactivatePreviousCertification(_user, _skillName);
        }

        // Add new certification
        userCertifications[_user].push(newCert);
        hasCertification[_user][_skillName] = true;

        // Update validator stats
        validators[msg.sender].certificationsIssued++;
        _updateValidatorReputation(msg.sender);

        // Update global skill stats
        skillCertificationCount[_skillName]++;

        // Update user's skill in ProfileRegistry
        try profileRegistry.verifySkill(_user, _skillName) {
            // Successfully updated in ProfileRegistry
        } catch {
            // Continue even if ProfileRegistry update fails
        }

        emit SkillCertified(_user, _skillName, _level, msg.sender, block.timestamp);
    }

    /**
     * @dev Revoke a skill certification (validator or owner only)
     */
    function revokeSkillCertification(
        address _user,
        string memory _skillName
    ) external nonReentrant whenNotPaused {
        require(hasCertification[_user][_skillName], 
                "SkillsValidation: No certification to revoke");

        // Find the active certification
        Certification[] storage certs = userCertifications[_user];
        bool found = false;
        
        for (uint i = 0; i < certs.length; i++) {
            if (W3rkUtils.compareStrings(certs[i].skillName, _skillName) && 
                certs[i].isActive) {
                
                // Check authorization (certifier or owner can revoke)
                require(certs[i].certifier == msg.sender || msg.sender == owner(),
                        "SkillsValidation: Not authorized to revoke");
                
                certs[i].isActive = false;
                found = true;
                break;
            }
        }

        require(found, "SkillsValidation: Active certification not found");

        hasCertification[_user][_skillName] = false;
        skillCertificationCount[_skillName]--;

        emit CertificationRevoked(_user, _skillName, msg.sender, block.timestamp);
    }

    /**
     * @dev Get all certifications for a user
     */
    function getUserCertifications(address _user) 
        external view returns (Certification[] memory) {
        return userCertifications[_user];
    }

    /**
     * @dev Get active certifications for a user
     */
    function getUserActiveCertifications(address _user) 
        external view returns (Certification[] memory) {
        Certification[] memory allCerts = userCertifications[_user];
        uint256 activeCount = 0;
        
        // Count active certifications
        for (uint i = 0; i < allCerts.length; i++) {
            if (allCerts[i].isActive) {
                activeCount++;
            }
        }
        
        // Create array of active certifications
        Certification[] memory activeCerts = new Certification[](activeCount);
        uint256 index = 0;
        
        for (uint i = 0; i < allCerts.length; i++) {
            if (allCerts[i].isActive) {
                activeCerts[index] = allCerts[i];
                index++;
            }
        }
        
        return activeCerts;
    }

    /**
     * @dev Check if address is valid validator for specific skill
     */
    function isValidValidator(address _validator, string memory _skillName) 
        public view returns (bool) {
        if (!validators[_validator].isActive) {
            return false;
        }
        
        string[] memory specs = validators[_validator].specializations;
        for (uint i = 0; i < specs.length; i++) {
            if (W3rkUtils.compareStrings(specs[i], _skillName)) {
                return true;
            }
        }
        
        return false;
    }

    /**
     * @dev Get validator information
     */
    function getValidatorInfo(address _validator) 
        external view returns (Validator memory) {
        return validators[_validator];
    }

    /**
     * @dev Get all validators for a specific skill
     */
    function getSkillValidators(string memory _skillName) 
        external view returns (address[] memory) {
        return skillValidators[_skillName];
    }

    /**
     * @dev Get available skills in the system
     */
    function getAvailableSkills() external view returns (string[] memory) {
        return availableSkills;
    }

    /**
     * @dev Get user's certification for specific skill
     */
    function getUserSkillCertification(address _user, string memory _skillName)
        external view returns (Certification memory cert, bool exists) {
        Certification[] memory certs = userCertifications[_user];
        
        for (uint i = 0; i < certs.length; i++) {
            if (W3rkUtils.compareStrings(certs[i].skillName, _skillName) && 
                certs[i].isActive) {
                return (certs[i], true);
            }
        }
        
        return (cert, false);
    }

    // Internal functions
    function _canUpgradeCertification(
        address _user, 
        string memory _skillName, 
        uint8 _newLevel
    ) internal view returns (bool) {
        Certification[] memory certs = userCertifications[_user];
        
        for (uint i = 0; i < certs.length; i++) {
            if (W3rkUtils.compareStrings(certs[i].skillName, _skillName) && 
                certs[i].isActive) {
                return _newLevel > certs[i].level;
            }
        }
        
        return true;
    }

    function _deactivatePreviousCertification(address _user, string memory _skillName) internal {
        Certification[] storage certs = userCertifications[_user];
        
        for (uint i = 0; i < certs.length; i++) {
            if (W3rkUtils.compareStrings(certs[i].skillName, _skillName) && 
                certs[i].isActive) {
                certs[i].isActive = false;
                break;
            }
        }
    }

    function _updateValidatorReputation(address _validator) internal {
        uint256 certCount = validators[_validator].certificationsIssued;
        uint256 newReputation = MIN_VALIDATOR_REPUTATION + (certCount * 10);
        
        // Cap at reasonable maximum
        if (newReputation > 10000) {
            newReputation = 10000;
        }
        
        validators[_validator].reputationScore = newReputation;
        validatorReputationScore[_validator] = newReputation;
    }

    function _removeValidatorFromSkill(address _validator, string memory _skillName) internal {
        address[] storage validatorList = skillValidators[_skillName];
        
        for (uint i = 0; i < validatorList.length; i++) {
            if (validatorList[i] == _validator) {
                // Move last element to current position and pop
                validatorList[i] = validatorList[validatorList.length - 1];
                validatorList.pop();
                break;
            }
        }
    }

    // Admin functions
    function addSkillToSystem(string memory _skillName) external onlyOwner {
        require(bytes(_skillName).length > 0, "SkillsValidation: Invalid skill name");
        require(!skillExists[_skillName], "SkillsValidation: Skill already exists");
        
        availableSkills.push(_skillName);
        skillExists[_skillName] = true;
    }

    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    // View functions
    function getTotalValidators() external view returns (uint256) {
        uint256 count = 0;
        // This would require additional tracking for efficiency
        return count;
    }

    function getTotalCertifications() external view returns (uint256) {
        uint256 total = 0;
        for (uint i = 0; i < availableSkills.length; i++) {
            total += skillCertificationCount[availableSkills[i]];
        }
        return total;
    }
}