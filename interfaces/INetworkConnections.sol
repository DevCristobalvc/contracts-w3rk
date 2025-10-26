// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title INetworkConnections
 * @dev Interface for professional networking and connections
 * @author W3RK Team
 */
interface INetworkConnections {
    // Events
    event ConnectionRequested(
        address indexed requester,
        address indexed target,
        string message,
        uint256 timestamp
    );
    event ConnectionAccepted(
        address indexed requester,
        address indexed accepter,
        uint256 timestamp
    );
    event ConnectionRejected(
        address indexed requester,
        address indexed rejecter,
        uint256 timestamp
    );
    event ConnectionRemoved(
        address indexed user1,
        address indexed user2,
        address initiator,
        uint256 timestamp
    );
    event EndorsementGiven(
        address indexed endorser,
        address indexed endorsed,
        string skillName,
        string message,
        uint256 timestamp
    );

    // Enums
    enum ConnectionStatus {
        None,
        Requested,
        Connected,
        Blocked
    }

    // Structs
    struct ConnectionRequest {
        address requester;
        address target;
        string message;
        uint256 requestedAt;
        ConnectionStatus status;
    }

    struct Connection {
        address user1;
        address user2;
        uint256 connectedAt;
        bool isActive;
        uint256 endorsementCount;
    }

    struct Endorsement {
        address endorser;
        string skillName;
        string message;
        uint256 endorsedAt;
        bool isActive;
    }

    // Functions
    function sendConnectionRequest(address _target, string memory _message) external;
    function acceptConnectionRequest(address _requester) external;
    function rejectConnectionRequest(address _requester) external;
    function removeConnection(address _connection) external;
    function blockUser(address _user) external;
    function unblockUser(address _user) external;

    function endorseSkill(
        address _user,
        string memory _skillName,
        string memory _message
    ) external;

    function getConnectionStatus(address _user1, address _user2) 
        external view returns (ConnectionStatus);
    function getUserConnections(address _user) 
        external view returns (address[] memory);
    function getPendingRequests(address _user) 
        external view returns (ConnectionRequest[] memory);
    function getUserEndorsements(address _user) 
        external view returns (Endorsement[] memory);
    function getConnectionCount(address _user) external view returns (uint256);
    function getEndorsementCount(address _user, string memory _skillName) 
        external view returns (uint256);
}