// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ZamaEthereumConfig} from "@fhevm/solidity/config/ZamaConfig.sol";
import {FHE} from "@fhevm/solidity/lib/FHE.sol";
import {euint32} from "@fhevm/solidity/lib/FHE.sol";

// multisig wallet with full confidentiality
contract VaultCore is ZamaEthereumConfig {
    using FHE for euint32;
    
    struct Vault {
        address[] owners;
        euint32 balance;
        uint256 requiredSignatures;
        mapping(address => bool) isOwner;
    }
    
    struct Transaction {
        address to;
        euint32 amount;
        uint256 nonce;
        mapping(address => bool) signatures;
        bool executed;
    }
    
    mapping(address => Vault) public vaults;
    mapping(address => mapping(uint256 => Transaction)) public transactions;
    mapping(address => uint256) public nonces;
    
    event VaultCreated(address indexed vault);
    event TransactionProposed(address indexed vault, uint256 indexed nonce);
    event TransactionExecuted(address indexed vault, uint256 indexed nonce);
    
    // create a new vault
    function createVault(
        address[] memory owners,
        uint256 requiredSignatures
    ) external {
        require(owners.length > 0, "No owners");
        require(requiredSignatures <= owners.length, "Invalid threshold");
        
        Vault storage vault = vaults[msg.sender];
        vault.owners = owners;
        vault.requiredSignatures = requiredSignatures;
        
        for (uint256 i = 0; i < owners.length; i++) {
            vault.isOwner[owners[i]] = true;
        }
        
        emit VaultCreated(msg.sender);
    }
    
    // propose transaction
    function proposeTransaction(
        address to,
        euint32 encryptedAmount
    ) external returns (uint256 nonce) {
        Vault storage vault = vaults[msg.sender];
        require(vault.owners.length > 0, "Vault not found");
        require(vault.isOwner[msg.sender], "Not owner");
        
        nonce = nonces[msg.sender]++;
        Transaction storage tx = transactions[msg.sender][nonce];
        tx.to = to;
        tx.amount = encryptedAmount;
        tx.nonce = nonce;
        tx.signatures[msg.sender] = true;
        tx.executed = false;
        
        emit TransactionProposed(msg.sender, nonce);
    }
    
    // sign transaction
    function signTransaction(address vault, uint256 nonce) external {
        Vault storage v = vaults[vault];
        require(v.isOwner[msg.sender], "Not owner");
        
        Transaction storage tx = transactions[vault][nonce];
        require(!tx.executed, "Already executed");
        require(!tx.signatures[msg.sender], "Already signed");
        
        tx.signatures[msg.sender] = true;
        
        // execute if enough signatures
        uint256 signatureCount = 0;
        for (uint256 i = 0; i < v.owners.length; i++) {
            if (tx.signatures[v.owners[i]]) {
                signatureCount++;
            }
        }
        
        if (signatureCount >= v.requiredSignatures) {
            tx.executed = true;
            emit TransactionExecuted(vault, nonce);
        }
    }
}

