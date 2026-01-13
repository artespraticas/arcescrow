// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/math/SafeMath.sol";

contract USDCEscrow {
    using SafeMath for uint256;

    struct Escrow {
        address payable sender;
        address payable receiver;
        uint256 amount;
        bool senderApproved;
        bool receiverApproved;
    }

    IERC20 public usdcToken;
    address public owner;
    uint256 public escrowCount;
    mapping(uint256 => Escrow) public escrows;

    event EscrowCreated(uint256 indexed escrowId, address sender, address receiver, uint256 amount);
    event EscrowApproved(uint256 indexed escrowId, address approver);
    event EscrowCompleted(uint256 indexed escrowId, address receiver, uint256 amount);
    event EscrowCancelled(uint256 indexed escrowId, address sender, uint256 amount);

    constructor(address _usdcAddress) {
        usdcToken = IERC20(_usdcAddress);
        owner = msg.sender;
    }

    function createEscrow(
        address payable _receiver,
        uint256 _amount
    ) external {
        require(_amount > 0, "Amount must be greater than zero");
        require(_receiver != address(0), "Invalid receiver address");

        escrowCount++;
        escrows[escrowCount] = Escrow({
            sender: payable(msg.sender),
            receiver: _receiver,
            amount: _amount,
            senderApproved: false,
            receiverApproved: false
        });

        // Transfer USDC from sender to this contract
        usdcToken.transferFrom(msg.sender, address(this), _amount);

        emit EscrowCreated(escrowCount, msg.sender, _receiver, _amount);
    }

    function approveEscrow(uint256 _escrowId) external {
        Escrow storage escrow = escrows[_escrowId];
        require(_escrowId <= escrowCount && _escrowId > 0, "Invalid escrow ID");
        require(!escrow.senderApproved || !escrow.receiverApproved, "Escrow already fully approved");

        if (msg.sender == escrow.sender) {
            escrow.senderApproved = true;
        } else if (msg.sender == escrow.receiver) {
            escrow.receiverApproved = true;
        } else {
            revert("Not authorized to approve");
        }

        emit EscrowApproved(_escrowId, msg.sender);

        if (escrow.senderApproved && escrow.receiverApproved) {
            _completeEscrow(_escrowId);
        }
    }

    function cancelEscrow(uint256 _escrowId) external {
        Escrow storage escrow = escrows[_escrowId];
        require(_escrowId <= escrowCount && _escrowId > 0, "Invalid escrow ID");
        require(msg.sender == escrow.sender, "Only sender can cancel");

        usdcToken.transfer(escrow.sender, escrow.amount);
        emit EscrowCancelled(_escrowId, escrow.sender, escrow.amount);
    }

    function _completeEscrow(uint256 _escrowId) internal {
        Escrow storage escrow = escrows[_escrowId];
        usdcToken.transfer(escrow.receiver, escrow.amount);
        emit EscrowCompleted(_escrowId, escrow.receiver, escrow.amount);
    }

    function getEscrow(uint256 _escrowId) external view returns (
        address payable sender,
        address payable receiver,
        uint256 amount,
        bool senderApproved,
        bool receiverApproved
    ) {
        Escrow storage escrow = escrows[_escrowId];
        return (
            escrow.sender,
            escrow.receiver,
            escrow.amount,
            escrow.senderApproved,
            escrow.receiverApproved
        );
    }
}
