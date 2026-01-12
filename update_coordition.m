%% 第一步：加载数据
clc; clear; close all;

% 1. 加载节点坐标数据（struct数组 groups）
load('node_groups.mat', 'groups');  % 变量名为 groups

% 检查groups结构体的字段名
disp('groups结构体字段:');
disp(fieldnames(groups));

% 显示第一个分组的字段和值（用于调试）
if ~isempty(groups)
    disp('第一个分组的内容:');
    disp(groups(1));
end

% 2. 加载循环数据
load('classified_data.mat', 'cycleData');

% 检查循环数据数量
numCycles = length(cycleData);
disp(['可用的循环数据数量: ', num2str(numCycles)]);

% 定义要使用的循环和权重
cyclesToUse = [1, 2, 3];  % 使用循环1,2,3
weights = [0.7, 0.2, 0.1];  % 对应权重

% 验证循环数据存在
if max(cyclesToUse) > numCycles
    error('请求的循环数据不存在！最大可用循环数: %d', numCycles);
end

% 验证权重和为1
if abs(sum(weights) - 1) > 1e-10
    error('权重之和必须为1！当前权重和: %.2f', sum(weights));
end

disp(['使用循环: ', num2str(cyclesToUse)]);
disp(['对应权重: ', num2str(weights)]);

%% 第二步：关联并更新坐标（使用加权平均位移）
% 初始化结构体，包含groupID字段
updatedGroups = struct('groupID', {}, 'originalNodes', {}, 'originalCoords', {}, ...
                       'displacements', {}, 'weightedDisplacements', {}, ...
                       'cycleDisplacements', {}, 'updatedCoords', {});

% 计数器，用于记录实际存储的分组数量
groupCounter = 0;

for i = 1:length(groups)
    % 提取当前分组的节点编号和坐标
    % 根据实际字段名调整
    if isfield(groups(i), 'nodeIDs')
        currentNodes = groups(i).nodeIDs(:);
    elseif isfield(groups(i), 'nodes')
        currentNodes = groups(i).nodes(:);
    else
        warning('分组 %d 没有找到节点编号字段，跳过', i);
        continue;
    end
    
    if isfield(groups(i), 'coordinates')
        originalCoords = groups(i).coordinates;
    elseif isfield(groups(i), 'coords')
        originalCoords = groups(i).coords;
    else
        warning('分组 %d 没有找到坐标字段，跳过', i);
        continue;
    end
    
    % 检查节点数是否匹配
    if length(currentNodes) ~= size(originalCoords, 1)
        warning('分组 %d 节点编号数量(%d)与坐标数量(%d)不匹配，跳过', ...
                i, length(currentNodes), size(originalCoords, 1));
        continue;
    end
    
    % 为每个循环查找匹配的节点
    validForAllCycles = true;
    cycleIndices = cell(1, length(cyclesToUse));
    cycleDisplacements = cell(1, length(cyclesToUse));
    
    for cycleIdx = 1:length(cyclesToUse)
        cycleNum = cyclesToUse(cycleIdx);
        currentCycleData = cycleData{cycleNum};
        
        % 匹配位移数据
        [isMember, idx] = ismember(currentNodes, currentCycleData.NodeIDs);
        validIdx = find(isMember);
        
        if isempty(validIdx)
            warning('分组 %d 在循环 %d 中无有效节点匹配位移数据', i, cycleNum);
            validForAllCycles = false;
            break;
        end
        
        % 存储匹配的索引
        cycleIndices{cycleIdx} = idx(validIdx);
        
        % 提取对应的位移分量 (UX,UY,UZ)
        cycleDisplacements{cycleIdx} = currentCycleData.Displacements(idx(validIdx), 1:3);
    end
    
    if ~validForAllCycles
        warning('分组 %d 无法在所有指定循环中找到匹配节点，跳过该组', i);
        continue;
    end
    
    % 验证所有循环的匹配节点相同
    if ~all(cellfun(@(x) isequal(x, cycleIndices{1}), cycleIndices))
        warning('分组 %d 在不同循环中匹配的节点不一致，跳过', i);
        continue;
    end
    
    % 计算加权平均位移
    weightedDisplacements = zeros(size(cycleDisplacements{1}));
    for cycleIdx = 1:length(cyclesToUse)
        weightedDisplacements = weightedDisplacements + weights(cycleIdx) * cycleDisplacements{cycleIdx};
    end
    
    % 更新坐标：原坐标 + 加权平均位移
    updatedCoords = originalCoords(validIdx, :) + weightedDisplacements;
    
    % 增加计数器
    groupCounter = groupCounter + 1;
    
    % 存储结果到新结构体，按顺序分配groupID
    updatedGroups(groupCounter).groupID = groupCounter;  % 按顺序编号：1, 2, 3...
    
    % 保留原始分组信息（如果有的话）
    if isfield(groups(i), 'zCoordinate')
        updatedGroups(groupCounter).zCoordinate = groups(i).zCoordinate;
    end
    
    % 存储原始数据
    updatedGroups(groupCounter).originalNodes = currentNodes(validIdx);
    updatedGroups(groupCounter).originalCoords = originalCoords(validIdx, :);
    
    % 存储位移数据
    updatedGroups(groupCounter).displacements = weightedDisplacements;  % 加权平均位移
    updatedGroups(groupCounter).weightedDisplacements = weightedDisplacements;  % 加权平均位移（重复字段，便于访问）
    
    % 存储各循环的位移（用于分析）
    for cycleIdx = 1:length(cyclesToUse)
        cycleNum = cyclesToUse(cycleIdx);
        fieldName = sprintf('cycle%d_displacements', cycleNum);
        updatedGroups(groupCounter).(fieldName) = cycleDisplacements{cycleIdx};
    end
    
    % 存储权重信息
    updatedGroups(groupCounter).weights = weights;
    updatedGroups(groupCounter).cyclesUsed = cyclesToUse;
    
    updatedGroups(groupCounter).updatedCoords = updatedCoords;
    
    % 显示进度
    fprintf('已处理分组 %d，分配新groupID=%d，匹配节点数：%d\n', ...
            i, groupCounter, length(validIdx));
    
    % 显示位移统计信息
    disp(['  加权平均位移范围: X[', num2str(min(weightedDisplacements(:,1))), ', ', ...
          num2str(max(weightedDisplacements(:,1))), '], Y[', ...
          num2str(min(weightedDisplacements(:,2))), ', ', ...
          num2str(max(weightedDisplacements(:,2))), '], Z[', ...
          num2str(min(weightedDisplacements(:,3))), ', ', ...
          num2str(max(weightedDisplacements(:,3))), ']']);
end

% 显示总结信息
disp('==============================================');
disp(['成功处理分组数: ', num2str(groupCounter), '/', num2str(length(groups))]);

%% 第三步：验证结果（输出第一组前5个节点）
if groupCounter > 0
    groupIdx = 1;  % 选择第一个分组
    if ~isempty(updatedGroups(groupIdx).originalNodes)
        disp('==============================================');
        disp(['分组 ID: ', num2str(updatedGroups(groupIdx).groupID), ' 更新前后坐标对比:']);
        disp(['使用的循环: ', num2str(updatedGroups(groupIdx).cyclesUsed)]);
        disp(['权重: ', num2str(updatedGroups(groupIdx).weights)]);
        disp('节点ID   | 原始坐标           | 加权平均位移   | 更新后坐标');
        disp('------------------------------------------------------------');
        for j = 1:min(5, size(updatedGroups(groupIdx).originalCoords, 1))
            nodeID = updatedGroups(groupIdx).originalNodes(j);
            orig = updatedGroups(groupIdx).originalCoords(j, :);
            dispVec = updatedGroups(groupIdx).weightedDisplacements(j, :);
            updated = updatedGroups(groupIdx).updatedCoords(j, :);
            fprintf('%6d   [%7.3f,%7.3f,%7.3f] + [%7.3f,%7.3f,%7.3f] = [%7.3f,%7.3f,%7.3f]\n', ...
                    nodeID, orig(1), orig(2), orig(3), dispVec(1), dispVec(2), dispVec(3), ...
                    updated(1), updated(2), updated(3));
        end
        
        % 显示各循环位移对比（第一个节点）
        if isfield(updatedGroups(groupIdx), 'cycle1_displacements')
            disp(' ');
            disp('第一个节点在各循环的位移对比:');
            disp('循环   | 权重   | UX       | UY       | UZ       ');
            disp('-----------------------------------------------');
            for cycleIdx = 1:length(cyclesToUse)
                cycleNum = cyclesToUse(cycleIdx);
                fieldName = sprintf('cycle%d_displacements', cycleNum);
                cycleDisp = updatedGroups(groupIdx).(fieldName)(1, :);
                fprintf('循环%d  | %.2f   | %7.3f  | %7.3f  | %7.3f\n', ...
                        cycleNum, weights(cycleIdx), ...
                        cycleDisp(1), cycleDisp(2), cycleDisp(3));
            end
        end
    else
        warning('分组 %d 无有效数据', groupIdx);
    end
else
    warning('没有成功处理任何分组！');
end

%% 第四步：保存更新后的数据
save('updated_groups_with_displacements_weighted.mat', 'updatedGroups');
disp('==============================================');
disp('已保存更新后的数据到: updated_groups_with_displacements_weighted.mat');

% 显示所有分组的groupID
if groupCounter > 0
    disp('所有分组的groupID:');
    for i = 1:length(updatedGroups)
        fprintf('分组 %d: groupID = %d, 节点数 = %d\n', ...
                i, updatedGroups(i).groupID, length(updatedGroups(i).originalNodes));
    end
end

%% 第五步：分析加权平均位移的统计特性
if groupCounter > 0
    disp('==============================================');
    disp('加权平均位移统计特性:');
    
    % 收集所有位移数据
    allDisplacements = [];
    for i = 1:length(updatedGroups)
        allDisplacements = [allDisplacements; updatedGroups(i).weightedDisplacements];
    end
    
    if ~isempty(allDisplacements)
        disp(['总位移向量数: ', num2str(size(allDisplacements, 1))]);
        disp('位移分量统计:');
        disp('方向 | 最小值   | 最大值   | 平均值   | 标准差');
        disp('---------------------------------------------');
        directions = {'X', 'Y', 'Z'};
        for dirIdx = 1:3
            dirData = allDisplacements(:, dirIdx);
            fprintf('%s    | %7.3f  | %7.3f  | %7.3f  | %7.3f\n', ...
                    directions{dirIdx}, ...
                    min(dirData), max(dirData), mean(dirData), std(dirData));
        end
    end
end
