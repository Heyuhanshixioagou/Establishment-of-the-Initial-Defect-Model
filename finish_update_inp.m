%% 第一步：加载原始 inp 文件和更新后的坐标数据
clc; clear; close all;

% 1. 加载更新后的节点坐标数据（带正弦系数的位移传递结果）
load('displacement_transfer_with_sine_scaling.mat', 'allResultGroups');

% 2. 读取原始的 inp 文件fin
inpFileName = 'ceshi.inp';  % 替换为你的实际文件名
newInpFileName = 'updated_model_with_sine_scaling.inp';  % 输出新文件名

fprintf('正在读取原始文件: %s...\n', inpFileName);
fileContent = fileread(inpFileName);  % 以文本形式读取整个文件

%% 第二步：提取节点部分并替换坐标
% 假设节点部分以 "*Node" 开头，以 "*Element" 或其他关键字结束
nodeSectionStart = strfind(fileContent, '*Node');  % 查找 "*Node" 起始位置
nodeSectionEnd = strfind(fileContent, '*Element'); % 查找 "*Element" 结束位置

if isempty(nodeSectionStart) || isempty(nodeSectionEnd)
    % 尝试其他可能的关键字
    possibleEndKeywords = {'*Element', '*Nset', '*Elset', '*Material', '*Boundary'};
    nodeSectionEnd = [];
    
    for i = 1:length(possibleEndKeywords)
        tempEnd = strfind(fileContent, possibleEndKeywords{i});
        if ~isempty(tempEnd)
            % 找到第一个在 nodeSectionStart 之后的关键字
            tempEnd = tempEnd(tempEnd > nodeSectionStart(1));
            if ~isempty(tempEnd)
                nodeSectionEnd = min(tempEnd);
                break;
            end
        end
    end
    
    if isempty(nodeSectionEnd)
        error('无法定位节点部分结束位置：请检查 inp 文件的格式');
    end
end

% 提取旧的节点部分内容（用于比对）
oldNodeSection = fileContent(nodeSectionStart:nodeSectionEnd-1);  % 节点部分的文本

%% 第三步：合并所有组的更新后坐标
% 从 allResultGroups 中提取所有节点和更新后的坐标
allUpdatedNodes = [];
allOriginalNodes = [];

fprintf('正在合并所有组的更新坐标...\n');

for i = 1:length(allResultGroups)
    group = allResultGroups(i);
    
    % 提取该组的节点ID和更新后的坐标
    nodes = group.originalNodes(:);  % 确保是列向量
    updatedCoords = group.updatedCoords;
    
    % 组合成 [节点ID, X, Y, Z] 格式
    groupData = [nodes, updatedCoords];
    
    % 添加到总数据中
    allUpdatedNodes = [allUpdatedNodes; groupData];
    
    % 显示进度
    fprintf('  组 %d: 添加了 %d 个节点\n', group.groupID, length(nodes));
end

% 按节点编号排序以确保顺序一致
allUpdatedNodes = sortrows(allUpdatedNodes, 1);

% 检查是否有重复节点
uniqueNodes = unique(allUpdatedNodes(:,1));
if length(uniqueNodes) < size(allUpdatedNodes, 1)
    warning('发现重复节点！正在处理重复项...');
    
    % 使用 accumarray 处理重复节点（取平均值）
    nodeIDs = allUpdatedNodes(:,1);
    coords = allUpdatedNodes(:,2:4);
    
    % 为每个节点计算平均坐标
    avgX = accumarray(nodeIDs, coords(:,1), [], @mean);
    avgY = accumarray(nodeIDs, coords(:,2), [], @mean);
    avgZ = accumarray(nodeIDs, coords(:,3), [], @mean);
    
    % 重建数据
    allUpdatedNodes = [(1:length(avgX))', avgX, avgY, avgZ];
    allUpdatedNodes = allUpdatedNodes(all(~isnan(avgX) & ~isnan(avgY) & ~isnan(avgZ)), :);
    
    fprintf('  处理后节点数: %d\n', size(allUpdatedNodes, 1));
end

fprintf('总共合并了 %d 个节点的更新坐标\n', size(allUpdatedNodes, 1));

%% 第四步：生成新的节点部分文本
fprintf('正在生成新的节点部分...\n');

% 生成新的节点部分的文本
newNodeSection = '*Node\n';
for i = 1:size(allUpdatedNodes, 1)
    % 格式: 节点编号, X, Y, Z
    newNodeSection = sprintf('%s%d, %.6f, %.6f, %.6f\n', newNodeSection, ...
        allUpdatedNodes(i,1), allUpdatedNodes(i,2), allUpdatedNodes(i,3), allUpdatedNodes(i,4));
    
    % 显示进度（每1000个节点显示一次）
    if mod(i, 1000) == 0
        fprintf('  已处理 %d/%d 个节点\n', i, size(allUpdatedNodes, 1));
    end
end

fprintf('节点部分生成完成\n');

%% 第五步：替换原始文件中的节点部分
fprintf('正在替换文件中的节点部分...\n');

% 替换旧节点部分为新节点部分
updatedFileContent = [fileContent(1:nodeSectionStart-1), newNodeSection, ...
                     fileContent(nodeSectionEnd:end)];

%% 第六步：写入新的 inp 文件
fprintf('正在写入新文件: %s...\n', newInpFileName);

fid = fopen(newInpFileName, 'w');  % 创建新文件
if fid == -1
    error('无法创建新文件，请检查写入权限！');
end

fprintf(fid, '%s', updatedFileContent);  % 写入全部内容
fclose(fid);

%% 第七步：验证和统计
fprintf('\n==============================================\n');
fprintf('成功生成新文件: %s\n', newInpFileName);
fprintf('操作完成！\n\n');

% 显示统计信息
disp('更新统计信息:');
disp('----------------------------------------------');

% 1. 节点数量统计
fprintf('总节点数: %d\n', size(allUpdatedNodes, 1));

% 2. 坐标范围统计
fprintf('X坐标范围: [%.6f, %.6f]\n', min(allUpdatedNodes(:,2)), max(allUpdatedNodes(:,2)));
fprintf('Y坐标范围: [%.6f, %.6f]\n', min(allUpdatedNodes(:,3)), max(allUpdatedNodes(:,3)));
fprintf('Z坐标范围: [%.6f, %.6f]\n', min(allUpdatedNodes(:,4)), max(allUpdatedNodes(:,4)));

% 3. 位移统计（与原始坐标比较）
% 首先需要获取原始坐标（从原始inp文件中提取）
fprintf('\n正在从原始文件中提取原始坐标用于对比...\n');

% 从原始节点部分提取原始坐标
oldNodeLines = strsplit(oldNodeSection, '\n');
oldNodeLines = oldNodeLines(~cellfun('isempty', oldNodeLines));  % 移除空行

% 跳过 "*Node" 行
oldNodeLines = oldNodeLines(2:end);

% 解析原始坐标
originalCoords = [];
for i = 1:min(length(oldNodeLines), 10000)  % 限制解析数量
    line = strtrim(oldNodeLines{i});
    if ~isempty(line)
        parts = strsplit(line, ',');
        if length(parts) >= 4
            nodeID = str2double(parts{1});
            x = str2double(parts{2});
            y = str2double(parts{3});
            z = str2double(parts{4});
            originalCoords = [originalCoords; nodeID, x, y, z];
        end
    end
end

% 按节点ID排序
originalCoords = sortrows(originalCoords, 1);

% 只比较共同的节点
commonNodeIDs = intersect(originalCoords(:,1), allUpdatedNodes(:,1));
if ~isempty(commonNodeIDs)
    % 提取共同节点的坐标
    [~, idxOrig] = ismember(commonNodeIDs, originalCoords(:,1));
    [~, idxUpdated] = ismember(commonNodeIDs, allUpdatedNodes(:,1));
    
    origSubset = originalCoords(idxOrig(idxOrig>0), 2:4);
    updatedSubset = allUpdatedNodes(idxUpdated(idxUpdated>0), 2:4);
    
    % 计算位移
    displacements = updatedSubset - origSubset;
    
    fprintf('\n位移统计（基于 %d 个共同节点）:\n', length(commonNodeIDs));
    fprintf('X方向位移范围: [%.6f, %.6f]\n', min(displacements(:,1)), max(displacements(:,1)));
    fprintf('Y方向位移范围: [%.6f, %.6f]\n', min(displacements(:,2)), max(displacements(:,2)));
    fprintf('Z方向位移范围: [%.6f, %.6f]\n', min(displacements(:,3)), max(displacements(:,3)));
    fprintf('最大总位移: %.6f\n', max(sqrt(sum(displacements.^2, 2))));
else
    fprintf('\n警告：无法从原始文件中提取足够的节点坐标进行对比\n');
end

% 4. 正弦系数影响统计
disp('----------------------------------------------');
disp('正弦系数影响统计:');

% 计算每组的总位移量
totalDisplacements = zeros(length(allResultGroups), 1);
for i = 1:length(allResultGroups)
    group = allResultGroups(i);
    if ~isempty(group.scaledDisplacements)
        % 计算该组所有节点的位移模量之和
        groupDisplacements = sqrt(sum(group.scaledDisplacements.^2, 2));
        totalDisplacements(i) = sum(groupDisplacements);
    end
end

% 显示前5个位移最大的组
[~, sortedIdx] = sort(totalDisplacements, 'descend');
fprintf('\n位移量最大的前5个组:\n');
fprintf('GroupID | 正弦系数 | 总位移量\n');
fprintf('-----------------------------\n');
for i = 1:min(5, length(sortedIdx))
    idx = sortedIdx(i);
    group = allResultGroups(idx);
    fprintf('%7d | %8.3f | %10.3f\n', ...
            group.groupID, group.scalingFactor, totalDisplacements(idx));
end

disp('==============================================');
disp('新文件保留了所有原始信息（单元、材料、边界条件等）');
disp('仅更新了节点坐标部分。');
