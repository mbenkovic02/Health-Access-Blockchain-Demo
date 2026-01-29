// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;


contract HealthAccessDemoV2 {
  
    address public hospital;

    enum RecordType { LAB, RX, MRI, NOTE }

    struct Record {
        bytes32 hash;       
        RecordType rtype;   
        uint256 timestamp;   
        string meta;        
    }

    // Pohrana zapisa: Pacijent (address) -> lista njegovih zapisa
    mapping(address => Record[]) private records;

    // Kontrola pristupa: Pacijent -> Doktor -> true/false (ima li ovlaštenje)
    mapping(address => mapping(address => bool)) private access;

    // Registracija doktora: bolnica određuje koje adrese se smatraju doktorima
    mapping(address => bool) public isDoctor;

    // --- Eventovi (audit trag) ---
    event DoctorRegistered(address indexed doctor);
    event DoctorUnregistered(address indexed doctor);

    event RecordAdded(address indexed patient, uint256 indexed recordIndex,
        bytes32 indexed recordHash, RecordType rtype, uint256 timestamp);

    event AccessGranted(address indexed patient, address indexed doctor);
    event AccessRevoked(address indexed patient, address indexed doctor);

    // Evidencija čitanja zapisa (audit)
    event RecordsAccessed(address indexed patient, address indexed accessor);

    // Hitni ("break-glass") pristup
    event EmergencyAccessUsed(address indexed patient, address indexed doctor, string reason);

    // --- Modifiers (kontrola dozvola na razini funkcija) ---
    modifier onlyHospital() {
        require(msg.sender == hospital, "Only hospital");
        _;
    }

    modifier onlyRegisteredDoctor(address doctor) {
        require(isDoctor[doctor], "Doctor not registered");
        _;
    }

    constructor() {
        hospital = msg.sender;
    }

    // --- Upravljanje doktorima (bolnica / admin) ---
    function registerDoctor(address doctor) external onlyHospital {
        isDoctor[doctor] = true;
        emit DoctorRegistered(doctor);
    }

    function unregisterDoctor(address doctor) external onlyHospital {
        isDoctor[doctor] = false;
        emit DoctorUnregistered(doctor);
    }

    // --- Upravljanje zapisima (pacijent) ---
    function addRecord(bytes32 recordHash, RecordType rtype, string calldata meta) external {
        records[msg.sender].push(Record({hash: recordHash, rtype: rtype, 
        timestamp: block.timestamp, meta: meta}));

        emit RecordAdded(msg.sender, records[msg.sender].length - 1, recordHash,
            rtype, block.timestamp);
    }

    // Pacijent daje pristup registriranom doktoru
    function grantAccess(address doctor) external onlyRegisteredDoctor(doctor) {
        access[msg.sender][doctor] = true;
        emit AccessGranted(msg.sender, doctor);
    }

    // Pacijent ukida pristup doktoru
    function revokeAccess(address doctor) external {
        access[msg.sender][doctor] = false;
        emit AccessRevoked(msg.sender, doctor);
    }

    // --- Hitni pristup (bolnica) ---

    /*
        Break-glass scenarij:
        Bolnica može dodijeliti hitni pristup doktoru (npr. pacijent bez svijesti).
        U stvarnim sustavima ovakav pristup mora biti strogo reguliran i auditiran.
    */
    function emergencyGrantAccess(address patient, address doctor, string calldata reason)
        external
        onlyHospital
        onlyRegisteredDoctor(doctor)
    {
        access[patient][doctor] = true;

        emit EmergencyAccessUsed(patient, doctor, reason);
        emit AccessGranted(patient, doctor);
    }

    // --- Čitanje zapisa ---
    function getRecords(address patient) external view returns (Record[] memory) {
        require(msg.sender == patient || access[patient][msg.sender], "No access");
        return records[patient];
    }

    /* Varijanta čitanja s audit zapisom */
    function getRecordsWithAudit(address patient) external returns (Record[] memory) {
        require(msg.sender == patient || access[patient][msg.sender], "No access");
        emit RecordsAccessed(patient, msg.sender);
        return records[patient];
    }

    function hasAccess(address patient, address doctor) external view returns (bool) {
        return access[patient][doctor];
    }
}



