# Virtual Power Plant Services

A Clarity smart contract designed to aggregate distributed energy resources for virtual power plant operations. Handles resource enrollment, dispatch coordination, performance tracking, and financial settlement across multiple energy assets.

Resource owners enroll their assets (batteries, solar arrays, generators) with capacity specifications, and the VPP operator coordinates dispatches when grid services are needed. The contract validates available capacity before each dispatch, tracks actual performance against commitments, and maintains running performance scores for each resource.

Performance monitoring updates scores based on delivery accuracy—if you commit 100kW and deliver 95kW, your score reflects that. This scoring helps operators prioritize reliable resources for critical dispatches. Settlement processing links payments to actual delivery rather than commitments, ensuring fair compensation.

The implementation uses separate tracking for resources, dispatch events, and operator resource lists. Each operator can manage up to 20 enrolled resources through a single principal. Capacity management ensures resources can't be over-committed, automatically reserving capacity during active dispatches and releasing it after performance recording.
