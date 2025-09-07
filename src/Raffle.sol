// SPDX-License-Identifier: MIT

pragma solidity 0.8.19;

import {VRFConsumerBaseV2Plus} from "@chainlink/contracts/src/v0.8/vrf/dev/VRFConsumerBaseV2Plus.sol";
import {VRFV2PlusClient} from "@chainlink/contracts/src/v0.8/vrf/dev/libraries/VRFV2PlusClient.sol";
/**
 * @title Raffle
 * @dev Implements Chainlink VRFv2.5.
 * @author Md Shafeequllah
 * @notice A simple contract for managing a raffle system.
 */

contract Raffle is VRFConsumerBaseV2Plus {

    // Type declarations

    enum RaffleState {
        OPEN,

        CALCULATING

    }


    // State variables
    uint16 private constant REQUEST_CONFIRMATIONS = 3;
    uint32 private constant NUM_WORDS = 1;
    uint256 private immutable i_entranceFee;
    address payable[] private s_players;
    uint256 private immutable i_interval;
    uint256 private immutable i_subscriptionId;
    uint32 immutable i_callbackGasLimit;
    uint256 private s_lastTimeStamp;
    bytes32 private immutable i_keyHash;
    address private s_recentWinner;
    RaffleState private s_raffleState;



    error Raffle__NotEnoughEthSent();
    error Raffle_TransferFailed();
    error Raffle__RaffleNotOpen();
    error Raffle_UpkeepNotNeeded(
        uint256 balance,
        uint256 playersLength,
        uint256 raffleState
    );

    event RaffleEntered(address indexed player);
    event WinnerPicked(address indexedwinner, uint256 indexed requestId);
    event RequestedRaffleWinner(uint256 indexed requestId);

    constructor(
        uint256 entranceFee,
        uint256 interval,
        address vrfCoordinator,
        bytes32 gasLane,
        uint256 subscriptionId,
        uint32 callbackGasLimit
    ) VRFConsumerBaseV2Plus(vrfCoordinator) {
        i_entranceFee = entranceFee;
        i_interval = interval;
        s_lastTimeStamp = block.timestamp;
        i_keyHash = gasLane;
        i_subscriptionId = subscriptionId;
        i_callbackGasLimit = callbackGasLimit;
        s_raffleState = RaffleState.OPEN;
    }

    function enterRaffle() external payable {
        //require(msg.value >= i_entranceFee, "Not enough ETH sent to enter the raffle");
        // Logic to add the participant to the raffle
        if (msg.value < i_entranceFee) {
            revert Raffle__NotEnoughEthSent();
        }

        if (s_raffleState != RaffleState.OPEN) {
            revert Raffle__RaffleNotOpen();
        }

        s_players.push(payable(msg.sender));

        emit RaffleEntered(msg.sender);
        //require(msg.value >= i_entranceFee, "Not enough ETH sent to enter the raffle");
    }

    /*
     * 
     * @param null @dev This function is called by the Chainlink Keeper network to check if upkeep is needed.
     * @return upkeepNeeded 
     * @return 
     */

    function checkUpkeep(bytes memory /*checkData*/) public view returns (bool upkeepNeeded, bytes memory /*performData*/ ) {
        bool timeHasPassed =  ((block.timestamp - s_lastTimeStamp) >= i_interval); 
            bool isOpen = (s_raffleState == RaffleState.OPEN);
            bool hasBalance = address(this).balance > 0;
            bool hasPlayers = s_players.length > 0;
            upkeepNeeded = timeHasPassed && isOpen && hasBalance && hasPlayers;
            return (upkeepNeeded, " ");  
    }


    function performUpkeep(bytes calldata /* performData */) external {
        
            (bool upkeepNeeded,) = checkUpkeep("");
            if (!upkeepNeeded) {
                revert Raffle_UpkeepNotNeeded(address(this).balance, s_players.length, uint256(s_raffleState));
            }

        s_raffleState = RaffleState.CALCULATING;

        VRFV2PlusClient.RandomWordsRequest memory request = VRFV2PlusClient.RandomWordsRequest({
            keyHash: i_keyHash,
            subId: i_subscriptionId,
            requestConfirmations: REQUEST_CONFIRMATIONS,
            callbackGasLimit: i_callbackGasLimit,
            numWords: NUM_WORDS,
            // Set nativePayment to true to pay for VRF requests with Sepolia ETH instead of LINK
            extraArgs: VRFV2PlusClient._argsToBytes(VRFV2PlusClient.ExtraArgsV1({nativePayment: false}))
        });

         uint256 requestId = s_vrfCoordinator.requestRandomWords(request);
        emit RequestedRaffleWinner(requestId);
    }

//CEI: Check-Effects-Interaction
    // Check: Ensure the raffle is in the correct state and the time interval has passed
    // Effects: Update the raffle state to CALCULATING and reset players
    // Interaction: Call Chainlink VRF to get random words

    // Callback function that Chainlink VRF will call with the random number
    // This function is called by the VRF Coordinator when the random number is ready
    // It will select a winner from the players based on the random number and reset the raffle
    // It will also transfer the contract's balance to the winner
    // It will emit an event with the winner's address and the request ID
    // It will revert if the transfer to the winner fails
    // It will reset the raffle state to OPEN and clear the players array
    // It will update the last timestamp to the current block timestamp
    // It will emit an event with the winner's address and the request ID
    // It will revert if the transfer to the winner fails
    // It will reset the raffle state to OPEN and clear the players array
    
  function fulfillRandomWords(uint256 requestId, uint256[] calldata randomWords) internal override{
    
     uint256 indexOfWinner = randomWords[0] % s_players.length;
     address payable recentWinner = s_players[indexOfWinner];
     s_recentWinner  = recentWinner;



        s_raffleState = RaffleState.OPEN;
        s_players = new address payable[](0);
        s_lastTimeStamp = block.timestamp;
        
     (bool success, ) = recentWinner.call{value: address(this).balance}("");
        if (!success) {
            revert Raffle_TransferFailed();
        }

        emit WinnerPicked(recentWinner, requestId);
  }
    /*getters*/
    function getEntranceFee() external view returns (uint256) {
            return i_entranceFee;
    }

    function getRaffleState () external view returns( RaffleState) {
        return s_raffleState;
    }
    function getPlayer(uint256 indexOfPlayer) external view returns(address) {
        return s_players[indexOfPlayer];
    }

    function getLastTimeStamp() external view returns(uint256) {
        return s_lastTimeStamp;
    }

    function getRecentWinner() external view returns(address) {
        return s_recentWinner;
    }

}
