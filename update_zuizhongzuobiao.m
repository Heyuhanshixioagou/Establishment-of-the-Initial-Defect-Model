clc; clear; close all;
%% 第一步：加载数据并提取第17组位移数据（作为源组）
load('updated_groups_with_displacements_weighted', 'updatedGroups');
% 查找第17组（源组）
sourceGroupID = 17;  % 可以方便地修改源组ID
sourceGroupIdx = find([updatedGroups.groupID] == sourceGroupID);
if isempty(sourceGroupIdx)
    error('未找到第%d组！请检查数据。', sourceGroupID);
end
fprintf('成功定位源组（ID=%d，索引: %d）\n', sourceGroupID, sourceGroupIdx);
% 提取第17组数据
sourceGroupData = updatedGroups(sourceGroupIdx);
sourceGroupNodes = sourceGroupData.originalNodes;          % 源组节点ID
sourceGroupOriginalCoords = sourceGroupData.originalCoords; % 源组原始坐标 (x,y,z)
sourceGroupDisplacements = sourceGroupData.displacements;   % 源组位移数据 (ux,uy,uz)
disp('源组信息:');
disp(['节点数量: ', num2str(length(sourceGroupNodes))]);
disp(['坐标范围: X[', num2str(min(sourceGroupOriginalCoords(:,1))), ',', ...
      num2str(max(sourceGroupOriginalCoords(:,1))), '], Y[', ...
      num2str(min(sourceGroupOriginalCoords(:,2))), ',', ...
      num2str(max(sourceGroupOriginalCoords(:,2))), '], Z[', ...
      num2str(min(sourceGroupOriginalCoords(:,3))), ',', ...
      num2str(max(sourceGroupOriginalCoords(:,3))), ']']);
%% 第二步：准备其他组的数据（排除源组）
% 获取所有组的ID
allGroupIDs = [updatedGroups.groupID];
allGroupIndices = 1:length(updatedGroups);
% 找出目标组（所有组，但源组的处理方式不同）
targetGroupIndices = allGroupIndices(allGroupIDs ~= sourceGroupID);
targetGroups = updatedGroups(targetGroupIndices);
disp('==============================================');
disp(['需要处理的目标组数量: ', num2str(length(targetGroups))]);
disp('目标组的ID:');
disp(allGroupIDs(targetGroupIndices));
%% 第三步：设置匹配容差
tolerance = 1e-6;
%% 第四步：显示正弦函数系数示例（包括源组）
disp('==============================================');
disp('正弦函数系数示例（前20个ID，包括源组）:');
disp('GroupID | 正弦系数 | 备注');
disp('----------------------------');
for id = 1:20
    coeff = getSineScalingFactor(id);
    if id == sourceGroupID
        remark = '← 源组';
    else
        remark = '';
    end
    fprintf('%7d | %8.3f | %s\n', id, coeff, remark);
end
% 显示源组的系数
sourceCoeff = getSineScalingFactor(sourceGroupID);
fprintf('\n源组(ID=%d)的正弦系数: %.3f\n', sourceGroupID, sourceCoeff);
%% 第五步：将源组位移应用到目标组（带正弦系数）
% 初始化结果结构
resultGroups = struct('groupID', {}, 'originalNodes', {}, 'originalCoords', {}, ...
                      'matchedSourceIdx', {}, 'appliedDisplacements', {}, ...
                      'scalingFactor', {}, 'scaledDisplacements', {}, ...
                      'updatedCoords', {}, 'matchingRate', {});
% 处理每个目标组
for i = 1:length(targetGroups)
    currentGroup = targetGroups(i);
    groupID = currentGroup.groupID;
    
    % 获取该组的正弦缩放系数
    scalingFactor = getSineScalingFactor(groupID);
    
    % 提取当前组数据
    targetNodes = currentGroup.originalNodes;
    targetCoords = currentGroup.originalCoords;
    numTargetNodes = length(targetNodes);
    
    % 预分配空间
    matchedSourceIdx = zeros(numTargetNodes, 1);  % 在源组中的匹配索引
    appliedDisplacements = zeros(numTargetNodes, 3);  % 原始应用的位移
    scaledDisplacements = zeros(numTargetNodes, 3);   % 缩放后的位移
    isMatched = false(numTargetNodes, 1);  % 是否匹配成功
    
    % 对当前组的每个节点，在源组中查找匹配
    for j = 1:numTargetNodes
        targetXY = targetCoords(j, 1:2);  % 目标节点的(x,y)
        
        % 在源组中查找匹配（调用函数）
        sourceIdx = findMatchingNode(targetXY, sourceGroupOriginalCoords, tolerance);
        
        if ~isempty(sourceIdx)
            % 匹配成功，应用源组的位移
            appliedDisplacements(j, :) = sourceGroupDisplacements(sourceIdx, :);
            
            % 应用正弦缩放系数
            scaledDisplacements(j, :) = appliedDisplacements(j, :) * scalingFactor;
            
            matchedSourceIdx(j) = sourceIdx;
            isMatched(j) = true;
        else
            % 无匹配，位移设为0
            appliedDisplacements(j, :) = [0, 0, 0];
            scaledDisplacements(j, :) = [0, 0, 0];
            matchedSourceIdx(j) = 0;
            isMatched(j) = false;
        end
    end
    
    % 计算匹配率
    matchingRate = sum(isMatched) / numTargetNodes;
    
    % 更新坐标：原始坐标 + 缩放后的位移
    updatedCoords = targetCoords + scaledDisplacements;
    
    % 存储结果
    resultGroups(i).groupID = groupID;
    resultGroups(i).originalNodes = targetNodes;
    resultGroups(i).originalCoords = targetCoords;
    resultGroups(i).matchedSourceIdx = matchedSourceIdx;  % 在源组中的索引（0表示无匹配）
    resultGroups(i).appliedDisplacements = appliedDisplacements;  % 原始位移
    resultGroups(i).scalingFactor = scalingFactor;  % 正弦缩放系数
    resultGroups(i).scaledDisplacements = scaledDisplacements;  % 缩放后位移
    resultGroups(i).updatedCoords = updatedCoords;
    resultGroups(i).matchingRate = matchingRate;
    
    % 显示进度
    fprintf('处理目标组 %d (ID=%d): 匹配率 = %.1f%%, 正弦系数 = %.3f\n', ...
            i, groupID, matchingRate*100, scalingFactor);
end
%% 第六步：添加源组本身到结果中（也使用正弦系数）
% 计算源组的正弦系数
sourceScalingFactor = getSineScalingFactor(sourceGroupID);
sourceGroupResult = struct(...
    'groupID', sourceGroupID, ...
    'originalNodes', sourceGroupNodes, ...
    'originalCoords', sourceGroupOriginalCoords, ...
    'matchedSourceIdx', (1:length(sourceGroupNodes))', ...  % 自身匹配
    'appliedDisplacements', sourceGroupDisplacements, ...
    'scalingFactor', sourceScalingFactor, ...  % 源组也使用正弦系数
    'scaledDisplacements', sourceGroupDisplacements * sourceScalingFactor, ...  % 应用系数
    'updatedCoords', sourceGroupOriginalCoords + sourceGroupDisplacements * sourceScalingFactor, ...
    'matchingRate', 1.0  );
% 合并所有结果
allResultGroups = [sourceGroupResult, resultGroups];
% 按groupID排序
[~, sortIdx] = sort([allResultGroups.groupID]);
allResultGroups = allResultGroups(sortIdx);
%% 第七步：验证和显示结果
disp('==============================================');
disp('位移传递结果汇总（带正弦系数）:');
disp('GroupID | 节点数 | 匹配率(%) | 正弦系数 | 平均缩放位移(X,Y,Z)');
disp('-------------------------------------------------------------');
for i = 1:length(allResultGroups)
    group = allResultGroups(i);
    
    % 计算平均缩放位移（只计算有匹配的节点）
    validScaledDisplacements = group.scaledDisplacements(group.matchedSourceIdx > 0, :);
    if ~isempty(validScaledDisplacements)
        meanScaledDisplacement = mean(validScaledDisplacements, 1);
    else
        meanScaledDisplacement = [0, 0, 0];
    end
    
    % 标记源组
    if group.groupID == sourceGroupID
        marker = '*';
    else
        marker = ' ';
    end
    
    fprintf('%7d%s| %6d | %8.1f | %8.3f | [%7.3f, %7.3f, %7.3f]\n', ...
            group.groupID, marker, length(group.originalNodes), ...
            group.matchingRate*100, group.scalingFactor, ...
            meanScaledDisplacement(1), meanScaledDisplacement(2), meanScaledDisplacement(3));
end
%% 第八步：显示正弦系数分布图
figure('Position', [100, 100, 800, 400]);
% 获取所有组的ID和系数
groupIDs = [allResultGroups.groupID];
scalingFactors = [allResultGroups.scalingFactor];
% 子图1：正弦系数随ID变化
subplot(1, 2, 1);
plot(groupIDs, scalingFactors, 'b-o', 'LineWidth', 2, 'MarkerSize', 6);
xlabel('Group ID');
ylabel('正弦缩放系数');
title('正弦系数随Group ID变化（所有组统一处理）');
grid on;
hold on;
% 标记源组
sourceIdx = find(groupIDs == sourceGroupID);
if ~isempty(sourceIdx)
    plot(groupIDs(sourceIdx), scalingFactors(sourceIdx), 'ro', 'MarkerSize', 10, 'LineWidth', 2);
    text(groupIDs(sourceIdx), scalingFactors(sourceIdx), sprintf('  源组(ID=%d)', sourceGroupID), 'FontSize', 10);
end
% 添加正弦函数曲线作为参考
xRange = min(groupIDs):0.1:max(groupIDs);
ySine = arrayfun(@(x) getSineScalingFactor(x), xRange);
plot(xRange, ySine, 'g--', 'LineWidth', 1.5, 'DisplayName', '正弦函数曲线');
legend('实际系数', '源组', '正弦函数曲线', 'Location', 'best');
% 子图2：系数分布直方图
subplot(1, 2, 2);
histogram(scalingFactors, 10, 'FaceColor', 'c', 'EdgeColor', 'b');
xlabel('正弦缩放系数');
ylabel('组数');
title('正弦系数分布');
grid on;
% 添加统计信息
meanFactor = mean(scalingFactors);
stdFactor = std(scalingFactors);
text(0.05, 0.95, sprintf('均值: %.3f\n标准差: %.3f\n源组系数: %.3f', ...
     meanFactor, stdFactor, scalingFactors(sourceIdx)), ...
     'Units', 'normalized', 'FontSize', 10, 'BackgroundColor', 'w');
%% 第九步：详细显示示例组的匹配情况
disp('==============================================');
disp('示例组详细情况（选择不同系数的组）:');
% 找到系数最小、中等、最大的组
[~, minIdx] = min(scalingFactors);
[~, maxIdx] = max(scalingFactors);
midIdx = round(length(scalingFactors)/2);
exampleIndices = [minIdx, midIdx, maxIdx];
for k = 1:length(exampleIndices)
    idx = exampleIndices(k);
    group = allResultGroups(idx);
    
    disp('----------------------------------------------');
    if group.groupID == sourceGroupID
        disp(['源组 ', num2str(group.groupID), ' 的详细情况:']);
    else
        disp(['组 ', num2str(group.groupID), ' 的详细情况:']);
    end
    disp(['正弦系数: ', num2str(group.scalingFactor, '%.3f')]);
    disp(['匹配率: ', num2str(group.matchingRate*100, '%.1f'), '%']);
    
    % 显示前5个节点的位移变化
    disp('前5个节点的位移变化:');
    disp('节点ID | 原始位移(X,Y,Z) | 缩放后位移(X,Y,Z) | 缩放比例');
    disp('-------------------------------------------------------');
    
    numToShow = min(5, length(group.originalNodes));
    for j = 1:numToShow
        if group.matchedSourceIdx(j) > 0
            origDisp = group.appliedDisplacements(j, :);
            scaledDisp = group.scaledDisplacements(j, :);
            
            % 计算缩放比例（如果有非零位移）
            if any(origDisp ~= 0)
                scaleRatio = norm(scaledDisp) / norm(origDisp);
            else
                scaleRatio = 0;
            end
            
            fprintf('%6d | [%6.3f,%6.3f,%6.3f] | [%6.3f,%6.3f,%6.3f] | %6.3f\n', ...
                    group.originalNodes(j), ...
                    origDisp(1), origDisp(2), origDisp(3), ...
                    scaledDisp(1), scaledDisp(2), scaledDisp(3), ...
                    scaleRatio);
        end
    end
end
%% 第十步：保存结果
save('displacement_transfer_with_sine_scaling.mat', 'allResultGroups');
disp('==============================================');
disp('已保存位移传递结果到: displacement_transfer_with_sine_scaling.mat');
%% 第十一步：生成统计报告
disp('==============================================');
disp('位移传递统计报告（带正弦系数）:');
% 1. 总体匹配率
totalNodes = 0;
totalMatched = 0;
for i = 1:length(allResultGroups)
    group = allResultGroups(i);
    totalNodes = totalNodes + length(group.originalNodes);
    totalMatched = totalMatched + sum(group.matchedSourceIdx > 0);
end
overallMatchingRate = totalMatched / totalNodes;
disp(['总体匹配率: ', num2str(overallMatchingRate*100, '%.1f'), '% (', ...
      num2str(totalMatched), '/', num2str(totalNodes), ')']);
% 2. 正弦系数统计
disp('正弦系数统计:');
disp(['最小值: ', num2str(min(scalingFactors), '%.3f'), ...
      ', 最大值: ', num2str(max(scalingFactors), '%.3f'), ...
      ', 平均值: ', num2str(mean(scalingFactors), '%.3f'), ...
      ', 标准差: ', num2str(std(scalingFactors), '%.3f')]);

% 3. 缩放后位移统计
allScaledDisplacements = vertcat(allResultGroups.scaledDisplacements);
validScaledDisplacements = allScaledDisplacements(any(allScaledDisplacements ~= 0, 2), :);

if ~isempty(validScaledDisplacements)
    disp('缩放后位移统计（排除零位移）:');
    disp('方向 | 最小值 | 最大值 | 平均值 | 标准差');
    disp('----------------------------------------');
    directions = {'X', 'Y', 'Z'};
    for dirIdx = 1:3
        dirData = validScaledDisplacements(:, dirIdx);
        fprintf('%4s | %7.3f | %7.3f | %7.3f | %7.3f\n', ...
                directions{dirIdx}, min(dirData), max(dirData), ...
                mean(dirData), std(dirData));
    end
end

% 4. 各组的匹配情况
disp(' ');
disp('各组匹配情况详情:');
for i = 1:length(allResultGroups)
    group = allResultGroups(i);
    matchedCount = sum(group.matchedSourceIdx > 0);
    
    if group.groupID == sourceGroupID
        status = '（源组）';
    else
        status = '';
    end
    
    fprintf('组 %2d%s: 系数=%.3f, %3d/%3d 节点匹配 (%.1f%%)\n', ...
            group.groupID, status, group.scalingFactor, matchedCount, ...
            length(group.originalNodes), group.matchingRate*100);
end

%% 第十二步：定义所有函数 - 必须在文件末尾

% 函数1：正弦函数系数生成器
function scalingFactor = getSineScalingFactor(groupID)
    % 正弦函数参数设置
    amplitude = 0.6;      % 振幅 - 控制系数变化范围
    frequency = 0.25;      % 频率 - 控制变化快慢
    phase = 0;            % 相位 - 控制起始位置
    offset = 1.0;         % 偏移 - 确保系数为正
    
    % 生成正弦函数系数
    % 系数 = 偏移 + 振幅 * sin(频率 * groupID + 相位)
    scalingFactor = offset + amplitude * sin(frequency * groupID + phase);
    
    % 可选：限制系数在合理范围内
    minFactor = 0.1;  % 最小缩放系数
    maxFactor = 2.0;  % 最大缩放系数
    scalingFactor = max(minFactor, min(maxFactor, scalingFactor));
end

% 函数2：在源组中查找与目标(x,y)匹配的节点
function matchedIdx = findMatchingNode(targetXY, sourceCoords, tolerance)
    % targetXY: 目标点的(x,y)坐标 [1x2]
    % sourceCoords: 源组的坐标 [nx3]
    % tolerance: 匹配容差
    
    % 计算欧氏距离（只考虑x,y）
    distances = sqrt(sum((sourceCoords(:,1:2) - targetXY).^2, 2));
    
    % 找到距离最小的点
    [minDist, minIdx] = min(distances);
    
    % 如果距离小于容差，则匹配成功
    if minDist < tolerance
        matchedIdx = minIdx;
    else
        matchedIdx = [];  % 无匹配
    end
end
