% 加载.mat文件
load('ExploreFil_A2M.mat', 'outNum');

% 检查outNum的格式
if ~iscell(outNum) || numel(outNum) ~= 7
    error('outNum应为1x7的cell数组');
end

% 提取节点编号（假设第1列是节点编号的循环列表）
nodeIDs = outNum{1};  % 例如：[1,2,...,1157,1,2,...,1157,...] 共5次循环
numNodesPerCycle =  3817;  % 每个循环的节点数
numCycles = numel(nodeIDs) / numNodesPerCycle;  % 计算循环次数

% 检查循环次数是否为整数
if mod(numCycles, 1) ~= 0
    error('节点编号的循环次数不是整数');
end

% 提取位移值（第2到7列），假设每列长度与节点编号一致
displacements = cell2mat(outNum(2:7));  % 转换为数值矩阵 Nx6

% 初始化按循环分类的存储结构
cycleData = cell(numCycles, 1);  % 每个cell存储一个循环的数据

% 分割数据到每个循环
for i = 1:numCycles
    % 当前循环的索引范围
    idxStart = (i-1)*numNodesPerCycle + 1;
    idxEnd = i*numNodesPerCycle;
    
    % 提取当前循环的节点编号和位移
    currentNodes = nodeIDs(idxStart:idxEnd);
    currentDisplacements = displacements(idxStart:idxEnd, :);
    
    % 存储为结构体数组
    cycleData{i} = struct(...
        'Cycle', i, ...
        'NodeIDs', currentNodes, ...
        'Displacements', currentDisplacements);
end

% 保存结果（可选）
save('classified_data.mat', 'cycleData');

% 显示第一个循环的前5个节点作为示例
disp('第1个循环的前5个节点数据：');
for k = 1:5
    fprintf('节点%d: 位移值 = %s\n', cycleData{1}.NodeIDs(k), ...
        mat2str(cycleData{1}.Displacements(k, :)));
end
