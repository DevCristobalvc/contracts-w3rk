// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Pausable.sol";
import "../interfaces/INetworkConnections.sol";
import "../interfaces/IProfileRegistry.sol";
import "../libraries/W3rkUtils.sol";

/**
 * @title NetworkConnections
 * @dev Professional networking system for W3RK platform
 * @author W3RK Team
 */
contract NetworkConnections is INetworkConnections, Ownable, ReentrancyGuard, Pausable {
    using W3rkUtils for string;

    // State variables
    IProfileRegistry public immutable profileRegistry;
    
    // Connection mappings
    mapping(address => mapping(address => ConnectionStatus)) public connectionStatus;
    mapping(address => address[]) public userConnections;
    mapping(address => mapping(address => bool)) public isConnected;
    mapping(address => ConnectionRequest[]) public pendingRequests;
    mapping(address => mapping(address => uint256)) public requestIndex;
    
    // Endorsement mappings
    mapping(address => Endorsement[]) public userEndorsements;
    mapping(address => mapping(string => uint256)) public skillEndorsementCount;
    mapping(address => mapping(address => mapping(string => bool))) public hasEndorsed;
    
    // Blocking system
    mapping(address => mapping(address => bool)) public isBlocked;
    mapping(address => address[]) public blockedUsers;
    
    // Connection tracking
    mapping(address => uint256) public userConnectionCount;
    
    // Constants
    uint256 public constant MAX_CONNECTIONS_PER_USER = 5000;
    uint256 public constant MAX_PENDING_REQUESTS = 100;
    uint256 public constant MAX_MESSAGE_LENGTH = 500;

    modifier onlyRegisteredUser() {
        require(profileRegistry.isRegistered(msg.sender), 
                "NetworkConnections: User not registered");
        _;
    }

    modifier validUser(address _user) {
        require(profileRegistry.isRegistered(_user), 
                "NetworkConnections: Target user not registered");
        require(_user != msg.sender, 
                "NetworkConnections: Cannot connect to yourself");
        _;
    }

    modifier notBlocked(address _user) {
        require(!isBlocked[_user][msg.sender], 
                "NetworkConnections: You are blocked by this user");
        require(!isBlocked[msg.sender][_user], 
                "NetworkConnections: You have blocked this user");
        _;
    }

    modifier validMessage(string memory _message) {
        require(bytes(_message).length <= MAX_MESSAGE_LENGTH, 
                "NetworkConnections: Message too long");
        _;
    }

    constructor(address _profileRegistryAddress) Ownable(msg.sender) {
        require(W3rkUtils.isValidAddress(_profileRegistryAddress), 
                "NetworkConnections: Invalid ProfileRegistry address");
        profileRegistry = IProfileRegistry(_profileRegistryAddress);
    }

    /**
     * @dev Send a connection request to another user
     */
    function sendConnectionRequest(address _target, string memory _message) 
        external onlyRegisteredUser validUser(_target) notBlocked(_target) 
        validMessage(_message) nonReentrant whenNotPaused {
        
        require(connectionStatus[msg.sender][_target] == ConnectionStatus.None,
                "NetworkConnections: Connection already exists or requested");
        require(pendingRequests[_target].length < MAX_PENDING_REQUESTS,
                "NetworkConnections: Target user has too many pending requests");
        require(userConnectionCount[msg.sender] < MAX_CONNECTIONS_PER_USER,
                "NetworkConnections: Maximum connections reached");

        // Create connection request
        ConnectionRequest memory newRequest = ConnectionRequest({
            requester: msg.sender,
            target: _target,
            message: _message,
            requestedAt: block.timestamp,
            status: ConnectionStatus.Requested
        });

        // Add to pending requests
        pendingRequests[_target].push(newRequest);
        requestIndex[_target][msg.sender] = pendingRequests[_target].length - 1;
        
        // Update status
        connectionStatus[msg.sender][_target] = ConnectionStatus.Requested;

        emit ConnectionRequested(msg.sender, _target, _message, block.timestamp);
    }

    /**
     * @dev Accept a connection request
     */
    function acceptConnectionRequest(address _requester) 
        external onlyRegisteredUser validUser(_requester) nonReentrant whenNotPaused {
        
        require(connectionStatus[_requester][msg.sender] == ConnectionStatus.Requested,
                "NetworkConnections: No pending request from this user");
        require(userConnectionCount[msg.sender] < MAX_CONNECTIONS_PER_USER,
                "NetworkConnections: Maximum connections reached");

        // Update connection status
        connectionStatus[_requester][msg.sender] = ConnectionStatus.Connected;
        connectionStatus[msg.sender][_requester] = ConnectionStatus.Connected;
        
        // Add to connections
        userConnections[msg.sender].push(_requester);
        userConnections[_requester].push(msg.sender);
        
        // Mark as connected
        isConnected[msg.sender][_requester] = true;
        isConnected[_requester][msg.sender] = true;
        
        // Update connection counts
        userConnectionCount[msg.sender]++;
        userConnectionCount[_requester]++;
        
        // Remove from pending requests
        _removePendingRequest(_requester, msg.sender);

        emit ConnectionAccepted(_requester, msg.sender, block.timestamp);
    }

    /**
     * @dev Reject a connection request
     */
    function rejectConnectionRequest(address _requester) 
        external onlyRegisteredUser nonReentrant whenNotPaused {
        
        require(connectionStatus[_requester][msg.sender] == ConnectionStatus.Requested,
                "NetworkConnections: No pending request from this user");

        // Reset status
        connectionStatus[_requester][msg.sender] = ConnectionStatus.None;
        
        // Remove from pending requests
        _removePendingRequest(_requester, msg.sender);

        emit ConnectionRejected(_requester, msg.sender, block.timestamp);
    }

    /**
     * @dev Remove an existing connection
     */
    function removeConnection(address _connection) 
        external onlyRegisteredUser nonReentrant whenNotPaused {
        
        require(isConnected[msg.sender][_connection], 
                "NetworkConnections: No connection exists");

        // Update status
        connectionStatus[msg.sender][_connection] = ConnectionStatus.None;
        connectionStatus[_connection][msg.sender] = ConnectionStatus.None;
        
        // Remove from connections
        isConnected[msg.sender][_connection] = false;
        isConnected[_connection][msg.sender] = false;
        
        // Update connection counts
        userConnectionCount[msg.sender]--;
        userConnectionCount[_connection]--;
        
        // Remove from arrays (expensive operation)
        _removeFromConnectionArray(msg.sender, _connection);
        _removeFromConnectionArray(_connection, msg.sender);

        emit ConnectionRemoved(msg.sender, _connection, msg.sender, block.timestamp);
    }

    /**
     * @dev Block a user
     */
    function blockUser(address _user) 
        external onlyRegisteredUser validUser(_user) nonReentrant whenNotPaused {
        
        require(!isBlocked[msg.sender][_user], 
                "NetworkConnections: User already blocked");

        isBlocked[msg.sender][_user] = true;
        blockedUsers[msg.sender].push(_user);

        // Remove existing connection if any
        if (isConnected[msg.sender][_user]) {
            removeConnection(_user);
        }

        // Remove any pending requests
        if (connectionStatus[_user][msg.sender] == ConnectionStatus.Requested) {
            _removePendingRequest(_user, msg.sender);
        }
        if (connectionStatus[msg.sender][_user] == ConnectionStatus.Requested) {
            _removePendingRequest(msg.sender, _user);
        }

        connectionStatus[msg.sender][_user] = ConnectionStatus.Blocked;
    }

    /**
     * @dev Unblock a user
     */
    function unblockUser(address _user) 
        external onlyRegisteredUser nonReentrant whenNotPaused {
        
        require(isBlocked[msg.sender][_user], 
                "NetworkConnections: User not blocked");

        isBlocked[msg.sender][_user] = false;
        connectionStatus[msg.sender][_user] = ConnectionStatus.None;
        
        // Remove from blocked users array
        _removeFromBlockedArray(msg.sender, _user);
    }

    /**
     * @dev Endorse a user's skill (must be connected)
     */
    function endorseSkill(
        address _user,
        string memory _skillName,
        string memory _message
    ) external onlyRegisteredUser validUser(_user) validMessage(_message) 
      nonReentrant whenNotPaused {
        
        require(isConnected[msg.sender][_user], 
                "NetworkConnections: Must be connected to endorse");
        require(bytes(_skillName).length > 0, 
                "NetworkConnections: Skill name cannot be empty");
        require(!hasEndorsed[msg.sender][_user][_skillName], 
                "NetworkConnections: Already endorsed this skill");

        // Create endorsement
        Endorsement memory newEndorsement = Endorsement({
            endorser: msg.sender,
            skillName: _skillName,
            message: _message,
            endorsedAt: block.timestamp,
            isActive: true
        });

        // Add to user endorsements
        userEndorsements[_user].push(newEndorsement);
        skillEndorsementCount[_user][_skillName]++;
        hasEndorsed[msg.sender][_user][_skillName] = true;

        emit EndorsementGiven(msg.sender, _user, _skillName, _message, block.timestamp);
    }

    /**
     * @dev Get connection status between two users
     */
    function getConnectionStatus(address _user1, address _user2) 
        external view returns (ConnectionStatus) {
        return connectionStatus[_user1][_user2];
    }

    /**
     * @dev Get all connections for a user
     */
    function getUserConnections(address _user) 
        external view returns (address[] memory) {
        return userConnections[_user];
    }

    /**
     * @dev Get pending connection requests for a user
     */
    function getPendingRequests(address _user) 
        external view returns (ConnectionRequest[] memory) {
        return pendingRequests[_user];
    }

    /**
     * @dev Get all endorsements for a user
     */
    function getUserEndorsements(address _user) 
        external view returns (Endorsement[] memory) {
        return userEndorsements[_user];
    }

    /**
     * @dev Get connection count for a user
     */
    function getConnectionCount(address _user) external view returns (uint256) {
        return userConnectionCount[_user];
    }

    /**
     * @dev Get endorsement count for a specific skill
     */
    function getEndorsementCount(address _user, string memory _skillName) 
        external view returns (uint256) {
        return skillEndorsementCount[_user][_skillName];
    }

    /**
     * @dev Get blocked users for a user
     */
    function getBlockedUsers(address _user) external view returns (address[] memory) {
        return blockedUsers[_user];
    }

    /**
     * @dev Check if two users are connected
     */
    function areConnected(address _user1, address _user2) 
        external view returns (bool) {
        return isConnected[_user1][_user2];
    }

    /**
     * @dev Get mutual connections between two users
     */
    function getMutualConnections(address _user1, address _user2) 
        external view returns (address[] memory) {
        address[] memory user1Connections = userConnections[_user1];
        address[] memory user2Connections = userConnections[_user2];
        
        // Count mutual connections first
        uint256 mutualCount = 0;
        for (uint i = 0; i < user1Connections.length; i++) {
            for (uint j = 0; j < user2Connections.length; j++) {
                if (user1Connections[i] == user2Connections[j]) {
                    mutualCount++;
                    break;
                }
            }
        }
        
        // Create mutual connections array
        address[] memory mutualConnections = new address[](mutualCount);
        uint256 index = 0;
        
        for (uint i = 0; i < user1Connections.length; i++) {
            for (uint j = 0; j < user2Connections.length; j++) {
                if (user1Connections[i] == user2Connections[j]) {
                    mutualConnections[index] = user1Connections[i];
                    index++;
                    break;
                }
            }
        }
        
        return mutualConnections;
    }

    // Internal functions
    function _removePendingRequest(address _requester, address _target) internal {
        uint256 index = requestIndex[_target][_requester];
        ConnectionRequest[] storage requests = pendingRequests[_target];
        
        if (index < requests.length && requests[index].requester == _requester) {
            // Move last element to current position and pop
            requests[index] = requests[requests.length - 1];
            requests.pop();
            
            // Update index for moved element
            if (requests.length > 0 && index < requests.length) {
                requestIndex[_target][requests[index].requester] = index;
            }
        }
        
        delete requestIndex[_target][_requester];
    }

    function _removeFromConnectionArray(address _user, address _connection) internal {
        address[] storage connections = userConnections[_user];
        
        for (uint i = 0; i < connections.length; i++) {
            if (connections[i] == _connection) {
                connections[i] = connections[connections.length - 1];
                connections.pop();
                break;
            }
        }
    }

    function _removeFromBlockedArray(address _user, address _blocked) internal {
        address[] storage blocked = blockedUsers[_user];
        
        for (uint i = 0; i < blocked.length; i++) {
            if (blocked[i] == _blocked) {
                blocked[i] = blocked[blocked.length - 1];
                blocked.pop();
                break;
            }
        }
    }

    // Admin functions
    function pause() external onlyOwner {
        _pause();
    }

    function unpause() external onlyOwner {
        _unpause();
    }

    // Emergency functions
    function emergencyRemoveConnection(address _user1, address _user2) 
        external onlyOwner {
        if (isConnected[_user1][_user2]) {
            connectionStatus[_user1][_user2] = ConnectionStatus.None;
            connectionStatus[_user2][_user1] = ConnectionStatus.None;
            isConnected[_user1][_user2] = false;
            isConnected[_user2][_user1] = false;
            userConnectionCount[_user1]--;
            userConnectionCount[_user2]--;
        }
    }

    // View functions
    function getTotalConnections() external view returns (uint256) {
        // This would require additional tracking for efficiency
        return 0;
    }

    function getProfileRegistryAddress() external view returns (address) {
        return address(profileRegistry);
    }
}