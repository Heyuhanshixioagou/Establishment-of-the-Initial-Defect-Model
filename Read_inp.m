% 读取INP文件
filename = 'ceshi.inp';
fid = fopen(filename, 'r');
if fid == -1
    error('无法打开文件');
end

% 初始化存储数组
nodes = [];
readingNodes = false;

% 解析文件
while ~feof(fid)
    line = fgetl(fid);
    
    % 检查是否进入节点部分
    if contains(line, '*Node')
        readingNodes = true;
        continue;
    end
    
    % 如果遇到下一个关键字，停止读取
    if readingNodes && startsWith(line, '*')
        break;
    end
    
    % 读取节点数据
    if readingNodes
        % 移除可能的空格和逗号分隔符问题
        line = strrep(line, ' ', '');
        data = sscanf(line, '%f,%f,%f,%f');
        if numel(data) == 4
            nodes = [nodes; data']; % [编号, x, y, z]
        end
    end
end
fclose(fid);

% 检查是否读到数据
if isempty(nodes)
    error('未找到节点数据');
end

% 按Z坐标分类
zCoords = nodes(:, 4); % 第4列是Z坐标
uniqueZCoords = unique(zCoords);
groups = struct();

% 为每个唯一的Z坐标创建组
for i = 1:length(uniqueZCoords)
    z = uniqueZCoords(i);
    mask = zCoords == z;
    groups(i).zCoordinate = z;
    groups(i).nodeIDs = nodes(mask, 1);     % 节点编号
    groups(i).coordinates = nodes(mask, 2:4); % 完整坐标
end

% 显示分组信息（可选）
for i = 1:length(groups)
    fprintf('Z = %.2f: %d个节点\n', groups(i).zCoordinate, length(groups(i).nodeIDs));
end

% 可选：将分组保存到MAT文件
save('node_groups.mat', 'groups');
