// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title W3rkUtils
 * @dev Utility library for W3RK platform
 * @author W3RK Team
 */
library W3rkUtils {
    
    /**
     * @dev Calculate reputation score based on profile completeness and verifications
     */
    function calculateReputationScore(
        uint256 _profileCompleteness,  // 0-100
        uint256 _verifiedSkills,      // Number of verified skills
        uint256 _networkConnections,   // Number of connections
        uint256 _cvVersions           // Number of CV versions published
    ) internal pure returns (uint256) {
        uint256 baseScore = _profileCompleteness * 10; // Max 1000 points
        uint256 skillBonus = _verifiedSkills * 50;     // 50 points per verified skill
        uint256 networkBonus = _networkConnections * 5; // 5 points per connection
        uint256 activityBonus = _cvVersions * 25;      // 25 points per CV update
        
        return baseScore + skillBonus + networkBonus + activityBonus;
    }

    /**
     * @dev Validate skill level (1-100)
     */
    function isValidSkillLevel(uint8 _level) internal pure returns (bool) {
        return _level >= 1 && _level <= 100;
    }

    /**
     * @dev Validate IPFS CID format (basic validation)
     */
    function isValidCID(string memory _cid) internal pure returns (bool) {
        bytes memory cidBytes = bytes(_cid);
        
        // Basic CID validation - debe empezar con 'Qm' y tener longitud apropiada
        if (cidBytes.length < 44 || cidBytes.length > 59) {
            return false;
        }
        
        return (cidBytes[0] == 'Q' && cidBytes[1] == 'm') || 
               (cidBytes[0] == 'b' && cidBytes[1] == 'a');
    }

    /**
     * @dev Generate content hash from string data
     */
    function generateContentHash(string memory _content) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(_content));
    }

    /**
     * @dev Check if address is valid (not zero address)
     */
    function isValidAddress(address _addr) internal pure returns (bool) {
        return _addr != address(0);
    }

    /**
     * @dev Calculate profile completeness percentage
     */
    function calculateProfileCompleteness(
        bool _hasName,
        bool _hasEmail,
        bool _hasCV,
        uint256 _skillsCount,
        bool _hasConnections
    ) internal pure returns (uint256) {
        uint256 completeness = 0;
        
        if (_hasName) completeness += 20;
        if (_hasEmail) completeness += 15;
        if (_hasCV) completeness += 30;
        if (_skillsCount > 0) {
            completeness += (_skillsCount >= 5) ? 25 : (_skillsCount * 5);
        }
        if (_hasConnections) completeness += 10;
        
        return completeness > 100 ? 100 : completeness;
    }

    /**
     * @dev Validate email format (basic validation)
     */
    function isValidEmail(string memory _email) internal pure returns (bool) {
        bytes memory emailBytes = bytes(_email);
        bool hasAt = false;
        bool hasDot = false;
        
        for (uint i = 0; i < emailBytes.length; i++) {
            if (emailBytes[i] == '@') {
                if (hasAt) return false; // Multiple @
                hasAt = true;
            }
            if (emailBytes[i] == '.' && hasAt) {
                hasDot = true;
            }
        }
        
        return hasAt && hasDot && emailBytes.length >= 5;
    }

    /**
     * @dev String comparison utility
     */
    function compareStrings(string memory a, string memory b) internal pure returns (bool) {
        return keccak256(abi.encodePacked(a)) == keccak256(abi.encodePacked(b));
    }
}