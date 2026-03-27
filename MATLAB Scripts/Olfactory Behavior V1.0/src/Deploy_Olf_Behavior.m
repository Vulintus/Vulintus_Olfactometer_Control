function Deploy_Olf_Behavior

% Licensed under the Vulintus Noncommercial Repository License 1.0.
% See the LICENSE file in the repository root.
% Commercial use is prohibited without prior written permission from
% Vulintus, Inc.

%
%Deploy_Olf_Behavior.m - Vulintus, Inc.
%
%   DEPLOY_OLF_BEHAVIOR collates all of the *.m file dependencies for the 
%   olfactory behavior program into a single *.m file.
%
%   UPDATE LOG:
%   2024-12-10 - Drew Sloan - Function first created.
%


start_script = 'Olf_Behavior_Startup.m';                                    %Set the expected name of the initialization script.
collated_filename = 'Olf_Behavior.m';                                       %Set the name for the collated script.

temp = which(start_script);                                                 %Find the location of the start script.
[path, ~, ~] = fileparts(temp);                                             %Grab the parts of the collated file.
path(strfind(path,'\src'):end) = [];                                        %Find the parent directory of the "src" folder.
collated_filename = fullfile(path,collated_filename);                       %Add the parent direction to the collated script.

exclude_fcns = {'Connect_OmniTrak_Beta'};                                   %Also don't include the beta version of Connect OmniTrak.

[collated_file, ~] = Vulintus_Collate_Functions(start_script,...
    collated_filename,...
    'DepFunFolder','on',...
    'RemoveOrphans','on',...
    'ExcludeFcns',exclude_fcns);                                            %Call the generalized function-collating script.

winopen(collated_file);                                                     %Open the newly collated *.m file.