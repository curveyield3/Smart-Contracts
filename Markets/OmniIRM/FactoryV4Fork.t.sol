// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;
struct Params { address loanToken; address collateralToken; address oracle; address irm; uint256 lltv; }
struct Market { uint128 supply; uint128 supplyShares; uint128 debt; uint128 debtShares; uint128 lastUpdate; uint128 fee; }
interface Vm {
    function readFile(string calldata) external view returns (string memory);
    function parseBytes(string calldata) external pure returns (bytes memory);
    function prank(address) external;
    function warp(uint256) external;
    function getBlockTimestamp() external view returns (uint256);
}
interface Factory {
    function governance() external view returns(address);
    function morpho() external view returns(address);
    function creationCodeStore(uint8) external view returns (address);
    function create(uint8,bytes calldata) external returns (address);
}
interface Governance {
    function safe() external view returns (address);
    function setFactory(address,bool) external;
    function approvedFactory(address) external view returns (bool);
}
interface Morpho {
    function isIrmEnabled(address) external view returns (bool);
    function createMarket(Params calldata) external;
    function market(bytes32) external view returns(Market memory);
    function supply(Params calldata,uint256,uint256,address,bytes calldata) external returns(uint256,uint256);
    function supplyCollateral(Params calldata,uint256,address,bytes calldata) external;
    function borrow(Params calldata,uint256,uint256,address,address) external returns(uint256,uint256);
    function repay(Params calldata,uint256,uint256,address,bytes calldata) external returns(uint256,uint256);
    function withdraw(Params calldata,uint256,uint256,address,address) external returns(uint256,uint256);
    function withdrawCollateral(Params calldata,uint256,address,address) external;
    function accrueInterest(Params calldata) external;
    function position(bytes32,address) external view returns(uint256,uint128,uint128);
}
contract FixtureToken {
    mapping(address=>uint256) public balanceOf;
    mapping(address=>mapping(address=>uint256)) public allowance;
    uint8 public constant decimals=18;
    function mint(address a,uint256 amount) external { balanceOf[a]+=amount; }
    function approve(address spender,uint256 amount) external returns(bool){ allowance[msg.sender][spender]=amount;return true; }
    function transfer(address to,uint256 amount) external returns(bool){ balanceOf[msg.sender]-=amount;balanceOf[to]+=amount;return true; }
    function transferFrom(address from,address to,uint256 amount) external returns(bool){
        allowance[from][msg.sender]-=amount;balanceOf[from]-=amount;balanceOf[to]+=amount;return true;
    }
    function aprReady() external pure returns(bool){return true;}
    function getAPR() external pure returns(uint256){return 0.1e18;}
}
contract FixtureSource {
    uint256 public pps=1e6;
    function changePps(uint256 x) external {pps=x;}
    function price() external pure returns(uint256){return 1e36;}
}
contract FactoryV4ForkTest {
    Vm constant vm=Vm(address(uint160(uint256(keccak256("hevm cheat code")))));
    Factory constant LEGACY=Factory(address(bytes20(hex"a3780fcbc4421a4bee91fb37e0c58471a8e25ec1")));
    address constant GOV=address(bytes20(hex"c715fc8944d565e27cc5598d8aeabb42e4ce71a0"));
    address constant CORE=address(bytes20(hex"cce2862aed7f2248063c3dcf6906582166c2b6ca"));
    Morpho constant M=Morpho(CORE);
    Factory factory;
    FixtureToken loan;
    FixtureToken coll;
    FixtureSource source;
    Params p;
    bytes32 id;
    event State(bytes32 step,uint256 borrowAssets,uint256 supplyAssets,uint256 walletLoan,uint256 walletColl,uint256 coreLoan,uint256 coreColl,uint256 supplyShares,uint256 debtShares,uint256 collateralShares);
    function setUp() external {
        assert(block.chainid==252 && LEGACY.governance()==GOV && LEGACY.morpho()==CORE);
        bytes memory init=abi.encodePacked(vm.parseBytes(vm.readFile("factory-init.hex")),abi.encode(GOV));
        address deployed;
        assembly ("memory-safe"){deployed:=create(0,add(init,32),mload(init))}
        require(deployed!=address(0),"exact factory init failed");
        factory=Factory(deployed);
        assert(factory.governance()==GOV && factory.morpho()==CORE);
        vm.prank(Governance(GOV).safe()); Governance(GOV).setFactory(deployed,true);
        assert(Governance(GOV).approvedFactory(deployed));
        loan=new FixtureToken(); coll=new FixtureToken(); source=new FixtureSource();
    }
    function _snapshot(bytes32 label) internal {
        Market memory m=M.market(id);
        (uint256 a,uint128 b,uint128 c)=M.position(id,address(this));
        emit State(label,m.debt,m.supply,loan.balanceOf(address(this)),coll.balanceOf(address(this)),loan.balanceOf(CORE),coll.balanceOf(CORE),a,b,c);
    }
    function _historical() internal view returns(bytes memory) {
        return abi.encode(CORE,address(coll),address(source),bytes4(keccak256("pps()")),uint256(0),uint256(0),uint256(0.5e18),uint256(1e18),uint256(0.5e18),uint256(0),uint256(10e18));
    }
    function testCreateAllExistingOptionsAndHistorical() external {
        for(uint8 i;i<7;i++) assert(factory.creationCodeStore(i).code.length>0);
        assert(M.isIrmEnabled(factory.create(0,abi.encode(CORE,address(this),address(coll),uint8(1),uint256(1e18),uint256(3.65e18)))));
        assert(M.isIrmEnabled(factory.create(1,abi.encode(CORE,address(this)))));
        assert(M.isIrmEnabled(factory.create(2,abi.encode(CORE,address(this)))));
        assert(M.isIrmEnabled(factory.create(3,abi.encode(CORE,uint256(0.1e18)))));
        assert(M.isIrmEnabled(factory.create(4,abi.encode(CORE,address(this),uint256(0),uint256(1e18),uint256(0.1e18),uint256(0.01e18),uint256(7),uint256(1)))));
        assert(M.isIrmEnabled(factory.create(5,abi.encode(CORE,address(this)))));
        assert(M.isIrmEnabled(factory.create(6,_historical())));
    }
    function testRejectUnsupportedTemplateAndWrongLength() external {
        (bool ok,bytes memory reason)=address(factory).call(abi.encodeCall(factory.create,(6,hex"")));
        assert(!ok&&bytes4(reason)==bytes4(keccak256("InvalidConstructorArgs()")));
        (ok,reason)=address(factory).call(abi.encodeCall(factory.creationCodeStore,(7)));
        assert(!ok&&bytes4(reason)==bytes4(keccak256("InvalidTemplate()")));
    }
    function testHistoricalTemplateFullLifecycle() external {
        address irm=factory.create(6,_historical());
        p=Params(address(loan),address(coll),address(source),irm,0.81e18); id=keccak256(abi.encode(p));
        M.createMarket(p);loan.mint(address(this),3000e18);coll.mint(address(this),2000e18);
        loan.approve(CORE,type(uint256).max);coll.approve(CORE,type(uint256).max);
        _snapshot("pre supply"); M.supply(p,1200e18,0,address(this),""); _snapshot("post supply");
        _snapshot("pre collateral"); M.supplyCollateral(p,1600e18,address(this),""); _snapshot("post collateral");
        _snapshot("pre borrow"); M.borrow(p,600e18,0,address(this),address(this)); _snapshot("post borrow");
        vm.warp(vm.getBlockTimestamp()+7 days); _snapshot("pre flat accrue"); M.accrueInterest(p); _snapshot("post flat accrue");
        assert(M.market(id).debt==600e18);
        vm.warp(vm.getBlockTimestamp()+7 days);source.changePps(101e4); _snapshot("pre gain accrue"); M.accrueInterest(p); _snapshot("post gain accrue");
        assert(M.market(id).debt==602999993749788723600);
        (,uint128 b,)=M.position(id,address(this)); _snapshot("pre repay"); M.repay(p,0,b,address(this),""); _snapshot("post repay");
        _snapshot("pre collateral exit"); M.withdrawCollateral(p,1600e18,address(this),address(this)); _snapshot("post collateral exit");
        (uint256 s,,)=M.position(id,address(this)); _snapshot("pre lender exit"); M.withdraw(p,0,s,address(this),address(this)); _snapshot("post lender exit");
        (uint256 a,uint128 x,uint128 y)=M.position(id,address(this)); assert(a==0&&x==0&&y==0&&M.market(id).debt==0&&coll.balanceOf(address(this))==2000e18);
    }
}
