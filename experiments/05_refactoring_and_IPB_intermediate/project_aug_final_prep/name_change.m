% Define old and new names
oldName = 'motion_estimation';
newName = 'motion_estimation';

% Find all .m files in the current folder
files = dir('*.m');

% Loop through each file and replace the string
for k = 1:length(files)
    filename = files(k).name;
    content = fileread(filename);
    if contains(content, oldName)
        updatedContent = strrep(content, oldName, newName);
        fid = fopen(filename, 'w');
        fwrite(fid, updatedContent);
        fclose(fid);
        fprintf('Updated: %s\n', filename);
    end
end

% Rename the function's own .m file if it exists
if exist([oldName '.m'], 'file')
    movefile([oldName '.m'], [newName '.m']);
    fprintf('Renamed file %s.m to %s.m\n', oldName, newName);
end