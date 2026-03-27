function Olf_Behavior

% Licensed under the Vulintus Noncommercial Repository License 1.0.
% See the LICENSE file in the repository root.
% Commercial use is prohibited without prior written permission from
% Vulintus, Inc.

%Collated: 2024-12-10, 03:03:40

Olf_Behavior_Startup;                                                       %Call the startup function.


%% ***********************************************************************
function Olf_Behavior_Startup

%Initialize some filenames and constants up here where it's easy to change.
desktop_path = fullfile(getenv('USERPROFILE'), 'Desktop', 'Olf_Behavior');  %Grab the user's desktop path.
if ~exist(desktop_path,'dir')                                               %If the desktop path doesn't already exist...
    mkdir(desktop_path);                                                    %Create the desktop path.
end
stage_file = [desktop_path '\Olf_Stages.xls*'];                             %Set the filename of the Excel file containing the stage information.
stage_file = dir(stage_file);                                               %Find the current file extension for the Excel file with the stage information.
if isempty(stage_file)                                                      %If no stage file was found...
    stage_file = which('Olf_Stages.xls');                                   %Locate the stage information text file.
else                                                                        %Otherwise, if the stage file was found...
    stage_file = [desktop_path '\' stage_file.name];                        %Grab the Excel file from the current direcotry.
end

%Create the GUI.
handles = Make_GUI;                                                         %Call the subfunction to make the GUI.
handles.ratname = [];                                                       %Create a field to hold the rat name.
Enable_All(handles,'off');                                                  %Disable all of the uicontrols until the Arduino is connected.

%Connect to the Arduino and check the booth number and available inputs.
handles.ardy = ArdyOlfactometer('listbox',handles.msgbox);                  %Connect to the Arduino, passing the listbox handle to receive messages.
if isempty(handles.ardy)                                                    %If the user cancelled connection to the Arduino...
    close(handles.mainfig);                                                 %Close the GUI.
    return                                                                  %Skip execution of any further code.
end
Clear_Msg([],[],handles.msgbox);                                            %Clear the original Arduino connection message out of the listbox.
temp = handles.ardy.port;                                                   %Grab the COM port for the Arduino connection.
Add_Msg(handles.msgbox,['-Arduino connected on port ' temp '.']);           %Show when the Arduino connection was successful in the messagebox.
handles.booth = handles.ardy.booth();                                       %Grab the booth number from the Arduino board.
set(handles.editbooth,'string',num2str(handles.booth));                     %Show the booth number on the GUI.

%Read in the stage information.
Add_Msg(handles.msgbox,'-Reading stage information...');                    %Show that stage information is being read. 
handles.stage = StageFileRead(stage_file);                                  %Read in the stage information from the Excel file.
temp = {handles.stage.description};                                         %Make a cell array holding the stage descriptions.
set(handles.popstage,'string',temp,'value',1);                              %Populate the stage selection listbox and set its value.
temp = stage_file(1:find(stage_file == '\',1,'last'));                      %Grab the path from the stage information Excel file.
handles.datapath = [temp 'Behavior Files\'];                                %Set the main path for saving data files.
if ~exist(handles.datapath,'dir')                                           %If the main data path doesn't already exist...
    mkdir(handles.datapath);                                                %Create the main data path.
end
Replace_Msg(handles.msgbox,'-Stage information loaded.');                   %Show that stage information was found. 

%Check to see if any of the valves are already labeled.
valve_file = [desktop_path '\' handles.ardy.port() '_Odor_Valve_List.txt']; %Set the filename of the text file containing the odor valve pairings.
valve_file = dir(valve_file);                                               %Find the current file extension for the Excel file with the stage information.
handles.odors = cell(24,1);                                                 %Create a cell array to hold odor names.
if ~isempty(valve_file)                                                     %If a valve assignment file was found...
    fid = fopen([desktop_path '\' valve_file.name],'r');                    %Open the text file for reading.
    temp = fread(fid,'*char')';                                             %Read in the odor valve assignments from the text file.
    fclose(fid);                                                            %Close the text file.
    a = find(temp == ':');                                                  %Find all of the colons in the file.
    b = [find(temp == 13), length(temp) + 1];                               %Find all of the carriage returns in the file.
    for i = 1:24                                                            %Step through each valve.
        handles.odors{i} = temp(a(i)+2:b(i)-1);                             %Pull each odor name out of the file.
    end
end
[handles.odors,changed] = Set_Odor_Names(handles.odors);                    %Have the user check the odor names.
if changed == 1                                                             %If the user changed any odor names.
    valve_file = [desktop_path '\' handles.ardy.port() ...
        '_Odor_Valve_List.txt'];                                            %Set the filename of the text file containing the odor valve pairings.
	fid = fopen(valve_file,'wt');                                           %Open a new text file to recieve session information.
    for i = 1:24                                                            %Step through each of the valves.
        fprintf(fid,'%s ',['Valve ' num2str(i) ':']);                       %Write a label for the valve number.
        if ~isempty(handles.odors{i})                                       %If there's an odor entered for this valve...
            fprintf(fid,'%s\n',handles.odors{i});                           %Write the odor number.
        else                                                                %Otherwise...
            fprintf(fid,'%s\n',['Unknown Odor ' char(64+i)]);               %Write the booth number.
        end
    end
    fclose(fid);                                                            %Close the text file.
end

%Set the callbacks for all the enabled uicontrols.
set(handles.editrat,'callback',@EditRat,'string',[]);                       %Set the callback for the rat name editbox.
set(handles.editbooth,'callback',@EditBooth);                               %Set the callback for the booth number editbox.
set(handles.popstage,'callback',@ChooseStage);                              %Set the callback for the stage pop-up menu.
set(handles.editnotes,'callback',@EditNotes,'string',[]);                   %Set the callback for the notes editbox.
set(handles.startbutton,'callback',@StartStop)                              %Set the callback for the Start/Stop button.
set(handles.pausebutton,'callback',@PauseSession)                           %Set the callback for the Pause button.
set(handles.feedbutton,'callback',@ManualFeed)                              %Set the callback for the Manual Feed button.
set(handles.mainfig,'CloseRequestFcn',@CloseProgram);                       %This function is called when the user tries to close the GUI.

handles.notes = [];                                                         %Create a field to hold notes on the filename.
handles.cur_stage = 1;                                                      %Set the current stage to the first listed.
handles.yticks = [];                                                        %Create a field to hold handles for y-tick labels.
set(handles.mainfig,'userdata',0);                                          %Set the run variable in the main figure's 'UserData' property to 0.
Enable_All(handles,'on');                                                   %Enable all of the uicontrols.
Add_Msg(handles.msgbox,'-Enter a subject name to get started.');            %Instruct the user to enter a subject name.
Load_Stage(handles);                                                        %Load the parameters for this stage.


%% This function displays the nosepoke states between sessions.
function ScanLoop(handles)
run = get(handles.mainfig,'userdata');                                      %Grab the run variable from the 'UserData' property on the main figure.
if run == -10                                                               %If the run variable is set to -10...
    return                                                                  %Skip execution of the rest of the function.
end
handles.ardy.clear();                                                       %Clear any residual values from the serial line.
run = -1;                                                                   %Set the run variable to -1 at the start.
set(handles.mainfig,'userdata',-1);                                         %Set the run variable in the main figure's 'UserData' property.
handles.ardy.clear();                                                       %Clear any residual values from the serial line.
while run == -1                                                             %Loop until the user starts a session or closes the program.
    try                                                                     %Try to grab the state of the nosepoke sensors.
        states = CheckPokes(handles.ardy);                                  %Check the state of the nosepoke sensors.
    catch                                                                   %If the nosepoke sensors are unavailable...
        return                                                              %Exit the idling function.
    end
    for i = 1:3                                                             %Step through the nosepoke sensors.
        if ~isnan(states(i))                                                %If a value was read for the nosepoke...
            temp = (1-states(i))*[0.7 0.7 0.7] + states(i)*[1 0 0];         %Create a color value that varies from gray to red.
            set(handles.ir_circle(i),'facecolor',temp);                     %Shade the indicators circle on the main plot relative to the signal value.
        end
    end
    run = get(handles.mainfig,'userdata');                                  %Grab the run variable from the 'UserData' property on the main figure.
    pause(0.1);                                                             %Pause for 100 milliseconds to keep from overwhelming the processor.
end


%% This function is the main behavioral loop. ************************************************************************
function BehaviorLoop(handles)

%Disable the editboxes and pop-up menus on the GUI
for i = {'editrat','editbooth','popstage','editnotes'}                      %Step through all of non-button uicontrols.
    set(handles.(i{1}),'enable','off');                                     %Disable each uicontrol.
end

%Create the text file to recieve the session data.
s = handles.cur_stage;                                                      %Save the current stage index in an easier-to-work-with variable.
temp = upper(['STAGE' num2str(handles.stage(s).number,'%03d')]);            %Grab the stage number and description.
filename = [handles.ratname '_' temp '_' datestr(now,30) '.txt'];           %Create a default filename for the rat.
[filename, temp] = uiputfile('*.txt','Create Session Data File',...
    [handles.datapath filename]);                                           %Ask the user to place the file or change the name, if they want to.
if filename(1) == 0                                                         %If the user pressed "cancel"...
    set(handles.startbutton,'string','START','foregroundcolor',[0 0.5 0]);  %Change the string on the Start/Stop button to make it say 'START'.
    set(handles.axes,'color','w');                                          %Color the axes gray to indicate the house lights are off.
    Enable_All(handles,'on');                                               %Enable all of the uicontrols.
    return;                                                                 %Skip execution of the rest of the function.
end
Clear_Msg([],[],handles.msgbox);                                            %Clear the original Arduino connection message out of the listbox.
Add_Msg(handles.msgbox,[datestr(now,13) ' - New session started.']);        %Show the user that a new session was started.
Add_Msg(handles.msgbox,[datestr(now,13) ' - Data will be saved to: '...
    filename '.']);                                                         %Show the user the chosen filename.
fid = fopen([temp, filename],'wt');                                         %Open a new text file to recieve session information.
clc;                                                                        %Clear the command prompt.
for f = [fid,1]                                                             %Print the text to the file and the command line.
    fprintf(f,'%s ','Subject:');                                            %Write a label for the rat's name.
    fprintf(f,'%s\n',handles.ratname);                                      %Write the rat's name.
    fprintf(f,'%s ','Date:');                                               %Write a label for the date.
    fprintf(f,'%s\n',datestr(now,1));                                       %Write the session date.
    fprintf(f,'%s ',['Stage ' num2str(handles.stage(s).number) ':']);       %Write a label for the stage.
    fprintf(f,'%s\n',handles.stage(s).description);                         %Write the stage description.
    fprintf(f,'%s ','Task:');                                               %Write a label for the task type.
    fprintf(f,'%s\n',handles.stage(s).task_type);                           %Write the task type.
    fprintf(f,'%s ','Booth:');                                              %Write a label for the booth number.
    fprintf(f,'%s\n',num2str(handles.booth));                               %Write the booth number.
    fprintf(f,'%s ','Notes:');                                              %Write a label for the notes.
    if ~isempty(handles.notes)                                              %If the user added any notes...
        fprintf(f,'%s\n\n',handles.notes);                                  %Write the notes.
    else                                                                    %Otherwise, if the user didn't add any notes...
        fprintf(f,'%s\n\n','none');                                         %Write 'none'.
    end
    fprintf(f,'%s\n','Odor Key:');                                          %Write a label for the odor-valve key.
    for i = 1:length(handles.stage(s).targets)                              %Step through each of the target odors.
        fprintf(f,'%s\t',['Target Valve #' ...
            num2str(handles.stage(s).targets(i)) ':']);                     %Write the valve number in a label for each target odor.
        fprintf(f,'%s\n',handles.odors{handles.stage(s).targets(i)});       %Write each target odor name.
    end
    for i = 1:length(handles.stage(s).distractors)                          %Step through each of the distractor odors.
        fprintf(f,'%s\t',['Distractor Valve #' ...
            num2str(handles.stage(s).distractors(i)) ':']);                 %Write the valve number in a label for each target odor.
        fprintf(f,'%s\n',handles.odors{handles.stage(s).distractors(i)});   %Write each target odor name.
    end
    fprintf(f,'\n%s\t','Trial');                                            %Write the column #1 label (trial).
    fprintf(f,'%s\t','Time');                                               %Write the column #2 label (time).
    fprintf(f,'%s\t','Valve Sequence');                                     %Write the column #3 label (valve sequence).
    fprintf(f,'%s\t','Outcome');                                            %Write the column #4 label (outcome).
    fprintf(f,'%s\t','Target Feeder');                                      %Write the column #5 label (target feeder).
    fprintf(f,'%s\t','Visited Feeder');                                     %Write the column #6 label (visited feeder).
    fprintf(f,'%s\t','Odor Duration (s)');                                  %Write the column #7 label (odor duration).
    fprintf(f,'%s\t','Inter-Odor Interval (s)');                            %Write the column #8 label (inter-odor interval).
    fprintf(f,'%s\t','Nosepoke Response (s)');                              %Write the column #9 label (nosepoke response).
    fprintf(f,'%s\n','Feeder Response (s)');                                %Write the column #10 label (feeder response).
end

%Stop the GUI idling process if it's running.
run = get(handles.mainfig,'userdata');                                      %Grab the run variable from the 'UserData' property on the main figure.
if run == -1                                                                %If the GUI is in idle mode...
    set(handles.mainfig,'userdata',0);                                      %Set the run variable in the main figure's 'UserData' property to 0 to stop idling.
    pause(0.1);                                                             %Pause for 100 milliseconds.
end
set(handles.axes,'color',[0.8 0.8 0.8]);                                    %Color the axes gray to indicate the house lights are off.
set(handles.lbltxt,'backgroundcolor',[0.8 0.8 0.8]);                        %Color the background of the IR sensor indicators label gray as well.
set(handles.pausebutton,'enable','on');                                     %Enable the pause button.
set(handles.feedbutton,'enable','on');                                      %Enable the manual feed button.

%Set the session timing parameters.
dur = handles.stage(s).odor_dur;                                            %Grab the odor duration.
isi = handles.stage(s).isi;                                                 %Grab the inter-odor interval.
if isnan(isi)                                                               %If the inter-odor interval wasn't set...
    isi = 0;                                                                %Set the inter-odor interval to zero.
end
task_type = handles.stage(s).task_type;                                     %Grab the task type.
association = 0;                                                            %Set the association property to a default of 0.
if strcmpi(task_type,'2AFC-Association')                                    %If the task type is a "2AFC-Association" task...
    task_type = '2AFC';                                                     %Simplify the task type to "2AFC".
    association = 1;                                                        %Set the association property to 1.
end
min_d = handles.stage(s).min_num_dist;                                      %Grab the minimum number of distractors per trial.
max_d = handles.stage(s).max_num_dist;                                      %Grab the maximum number of distractors per trial.

%Set some static parameters on the Arduino.
handles.ardy.set_odor_dur(1000*dur);                                        %Set the odor duration on the Arduino.
handles.ardy.set_odor_isi(1000*(dur+isi));                                  %Set the onset-to-onset inter-odor interval on the Arduino.
handles.ardy.set_feed_dur(1000*handles.stage(s).reward_dur);                %Set the reward valve duration.
handles.ardy.set_odor_delay(1000*handles.stage(s).delay);                   %Set the first odor onset delay.
handles.ardy.clear();                                                       %Clear any trash off of the serial line.

%Initialize some session variables.
trial = 0;                                                                  %Make a counter to count trials.
hits = [0,0];                                                               %Make a counter to count the number of hits.
run = 1;                                                                    %Set the run variable to 1.
set(handles.mainfig,'userdata',1);                                          %Save the run variable to the main figure's 'UserData' property.
states = zeros(1,3);                                                        %Create a matrix to hold IR sensor states.
session_start = now;                                                        %Save the session start time.
plotdata = [0 0 0];                                                         %Create a new matrix to hold the historical hitrate.
time_out = 0;                                                               %Create matrix to track time-outs.
warn_txt = [];                                                              %Create a matrix to hold handles for any warning text objects.
plotcolors = [1:-0.01:0; 0:0.01:1; zeros(1,101)]';                          %Create a colorscale to show performance at a glance.
plotcolors(plotcolors~=1) = plotcolors(plotcolors~=1) + ...
    0.5*(1-plotcolors(plotcolors~=1));                                      %Lighten up all of the performance colors.
tc = 86400;                                                                 %Save the number of seconds in a day for easy reference.
feedings = 0;                                                               %Make a counter to count the number of feedings.

while run > 0                                                               %Loop until the user cancels the session.
    trial = trial + 1;                                                      %Increment the trial counter.
    
    %Create the odor sequence and load it to the Arduino.
    if hits(1) + 1 > length(min_d)                                          %If we've run out of odor number minimums to increment...
        a = min_d(end);                                                     %Grab the last odor number minimum listed...
    else                                                                    %Otherwise...
        a = min_d(hits(1) + 1);                                             %Grab the odor number minimum corresponding to the current hit count.
    end
    if hits(1) + 1 > length(max_d)                                          %If we've run out of odor number maximums to increment...
        b = max_d(end);                                                     %Grab the last odor number maximum listed...
    else                                                                    %Otherwise...
        b = max_d(hits(1) + 1);                                             %Grab the odor number maximum corresponding to the current hit count.
    end
    n = round(rand*(b-a)+a);                                                %Randomly select a number of distractors.
    seq = zeros(1,n+1);                                                     %Create a matrix to hold the valve sequence.
    for i = 1:n                                                             %Step through each distractor.
        a = ceil(rand*length(handles.stage(s).distractors));                %Randomly select a distractor valve number.
        seq(i) = handles.stage(s).distractors(a);                           %Set each distractor to the randomly selected valve.
    end
    catch_trial = (rand <= handles.stage(s).catch_trial_prob);              %Determine if this trial will be a catch trial.
    if catch_trial == 0                                                     %If this trial isn't a catch trial...
        a = ceil(rand*length(handles.stage(s).targets));                    %Randomly select a target valve number.
        seq(end) = handles.stage(s).targets(a);                             %Set the target to the randomly selected valve.
        target_feeder = 'R';                                                %Set the target feeder to the right feeder.
    else                                                                    %Otherwise, if this trial is a catch trial...
        a = ceil(rand*length(handles.stage(s).distractors));                %Randomly select a distractor valve number.
        seq(end) = handles.stage(s).distractors(a);                         %Set last odor to be a distractor with a randomly selected valve.
        if strcmpi(task_type,'2AFC')                                        %If the task is a 2AFC task...
            target_feeder = 'L';                                            %Set the target feeder to the left feeder.
        else                                                                %Otherwise, if the task is a Go/NoGo task...
            target_feeder = 'N';                                            %Set the target feeder to none.
        end
    end
    handles.ardy.set_queue(seq);                                            %Set the odor sequence on the Arduino.
    
    %Set the response time windows for this trial.
    holdtime = (length(seq)-1)*(dur+isi) + handles.stage(s).delay;          %Calculate the distractor duration, in seconds.
%     disp(['Delay: ' num2str(handles.stage(s).delay) ' s']);       
%     disp(['Holdtime: ' num2str(holdtime) ' s']);         
    minpoke = handles.stage(s).min_poke_response;                           %Grab the minimum nosepoke response times.
    if hits(1) + 1 > length(minpoke)                                        %If we've run out of minimum nosepoke response times to increment...
        minpoke = minpoke(end);                                             %Grab the last minimum nosepoke response time listed...
    else                                                                    %Otherwise...
        minpoke = minpoke(hits(1) + 1);                                     %Grab the minimum nosepoke response time corresponding to the current hit count.
    end
    minpoke = (holdtime + minpoke)/tc;                                      %Convert the minimum nosepoke response time from seconds to days.
    maxpoke = handles.stage(s).max_poke_response;                           %Grab the maximum nosepoke response times.
    if hits(1) + 1 > length(maxpoke)                                        %If we've run out of maximum nosepoke response times to increment...
        maxpoke = maxpoke(end);                                             %Grab the last maximum nosepoke response time listed...
    else                                                                    %Otherwise...
        maxpoke = maxpoke(hits(1) + 1);                                     %Grab the maximum nosepoke response time corresponding to the current hit count.
    end
    maxpoke = (holdtime + maxpoke)/tc;                                      %Convert the maximum nosepoke response time from seconds to days.    
    maxfeed = handles.stage(s).max_feed_response;                           %Grab the maximum feeder response times.
    if hits(1) + 1 > length(maxfeed)                                        %If we've run out of maximum feeder response times to increment...
        maxfeed = maxfeed(end);                                             %Grab the last maximum feeder response time listed...
    else                                                                    %Otherwise...
        maxfeed = maxfeed(hits(1) + 1);                                     %Grab the maximum feeder response time corresponding to the current hit count.
    end
    maxfeed = (holdtime + maxfeed)/tc;                                      %Convert the maximum feeder response time from seconds to days.
    outcome = 'Nonresponse';                                                %Assume an outcome of nonresponse by default.
    visited_feeder = 'N';                                                   %Assume no feeder will be visited by default.
    trial_start = 0;                                                        %Set the trial start time to zero to show that no trial is yet initiated.
    
    %Show the trial timing as a diagram on the man GUI axes.
    txt = ['Trial ' num2str(trial) ':'];                                    %Show the trial number above the odor sequence diagram.
    if hits(2) == 0                                                         %If there are no completed trials yet...
        plotdata(end+1,:) = [(now-session_start)*1440, 0, 0];               %Plot a zero for the hit rate.
    else                                                                    %Otherwise, if there are completed trials...
        plotdata(end+1,:) = [(now-session_start)*1440, hits(1)/hits(2), 0]; %Plot the hit rate at this time.
    end
    if hits(2) > 0                                                          %If there's any completed trials....
        temp = plotcolors(floor(100*hits(1)/hits(2))+1,:);                  %Set the plot color according to performance.
    else                                                                    %Otherwise, if there's no completed trials...
        temp = [0 0 0.5];                                                   %Set the plot color to dark blue.
    end
    handles = Plot_Sequence(seq,txt,plotdata,1,'time (min)','hit rate',...
        temp,handles);                                                      %Call the subfunction to plot the trial diagram.
    set(handles.hittxt,'string',['Hit Rate - ' num2str(hits(1)) '/'...
        num2str(hits(2)) ' - ' num2str(100*hits(1)/hits(2),'%1.0f') '%']);  %Show the hit rate in the hit rate label.
    
    %Loop until the end of any remaining time-out time.
    if now < time_out                                                       %If we're currently in a time_out...
        set(handles.axes,'color',[0.8 0.8 0.8]);                            %Color the axes gray to indicate the house lights are off.    
        set(handles.lbltxt,'backgroundcolor',[0.8 0.8 0.8]);                %Color the background of the IR sensor indicators label gray as well.
        warn_txt = text(mean(xlim),mean(ylim),...
            ['Time Out (' num2str(ceil((time_out-now)*tc)) ')'],...
            'horizontalalignment','center','verticalalignment','middle',...
            'fontsize',16,'fontweight','bold','margin',10,...
            'edgecolor','k','backgroundcolor','w');                         %Create text to show that the rat is in time-out.
    end
    while run == 1 && now < time_out                                        %Loop until the end of the time-out...
        states = CheckPokes(handles.ardy);                                  %Check the state of the nosepoke sensors.
        for i = 1:3                                                         %Step through the nosepoke sensors.
            if ~isnan(states(i))                                            %If a value was read for the nosepoke...
                temp = (1-states(i))*[0.7 0.7 0.7] + states(i)*[1 0 0];     %Create a color value that varies from gray to red.
                set(handles.ir_circle(i),'facecolor',temp);                 %Shade the indicators circle on the main plot relative to the signal value.
            end
        end
        set(handles.timetxt,'string',...
            ['Session Time: ' datestr(now-session_start,13)]);              %Update the session timer text object.
        set(warn_txt,'string',...
            ['Time Out (' num2str(ceil((time_out-now)*tc)) ')']);           %Update the countdown on the time-out text.     
        pause(0.05);                                                        %Pause for 50 milliseconds to keep from maxing out the processor.
        run = get(handles.mainfig,'userdata');                              %Grab the run variable from the 'UserData' property on the main figure.
    end
    time_out = 0;                                                           %Reset the time-out duration to zero.
    if ishandle(warn_txt)                                                   %If any warning text is showing...
        delete(warn_txt);                                                   %Delete the warning text object.
    end
    
    %Wait for a detected poke on the center nosepoke.
    set(handles.axes,'color','w');                                          %Color the axes white to indicate the house lights are on.
    set(handles.lbltxt,'backgroundcolor','w');                              %Color the background of the IR sensor indicators label white as well.
    handles.ardy.lights(1);                                                 %Turn on the cage lights.
    while run == 1 && states(2) < 0.5                                       %Loop until a poke is detected on the center poke.
        states(2) = CheckPokes(handles.ardy,2);                             %Check the state of the nosepoke sensors.
        temp = (1-states(2))*[0.7 0.7 0.7] + states(2)*[1 0 0];             %Create a color value that varies from gray to red.
        set(handles.ir_circle(2),'facecolor',temp);                         %Shade the indicators circle on the main plot relative to the signal value.
        set(handles.timetxt,'string',...
            ['Session Time: ' datestr(now-session_start,13)]);              %Update the session timer text object.
        pause(0.05);                                                        %Pause for 50 milliseconds to keep from maxing out the processor.
        run = get(handles.mainfig,'userdata');                              %Grab the run variable from the 'UserData' property on the main figure.
    end
    
    %Initiate a trial if the behavior loop if the run variable is still 1.
    if run == 1                                                             %If the user hasn't paused or stopped the session...
%         disp(['Min. nosepoke response: ' num2str(tc*minpoke) ' s']);
%         disp(['Max. nosepoke response: ' num2str(tc*maxpoke) ' s']);
%         disp(['max. feeder response: ' num2str(tc*maxfeed) ' s']);
        trial_start = now;                                                  %Set the trial start time.
        handles.ardy.enable(1);                                             %Start the odor sequence.
        temp = num2str(seq,'%1.0f-');                                       %Convert the sequence to a string.
        temp(temp == ' ') = [];                                             %Kick out all spaces from the string.
        Add_Msg(handles.msgbox,[datestr(now,13) ' - Starting trial ' ...
            num2str(trial) ' - Sequence: ' temp(1:end-1) '...']);           %Show the user that the trial is starting in the messagebox.
    end
        
    %Wait for the rat to pull out of the center nosepoke.
    while run == 1 && states(2) >= 0.5 && (now-trial_start) <= maxpoke      %Loop until the rat leaves the poke or the end of the maximum nosepoke response time.
        pause(0.001);                                                       %Pause for 1 millisecond to keep from maxing out the processor.
        states = CheckPokes(handles.ardy);                                  %Check the state of the nosepoke sensors.
        for i = 1:3                                                         %Step through the nosepoke sensors.
            if ~isnan(states(i))                                            %If a value was read for the nosepoke...
                temp = (1-states(i))*[0.7 0.7 0.7] + states(i)*[1 0 0];     %Create a color value that varies from gray to red.
                set(handles.ir_circle(i),'facecolor',temp);                 %Shade the indicators circle on the main plot relative to the signal value.
            end
        end
        set(handles.timetxt,'string',...
            ['Session Time: ' datestr(now-session_start,13)]);              %Update the session timer text object.
        set(handles.rat_line,'xdata',[1,1]*tc*(now-trial_start));           %Adjust the position of the current time indicator line.
        run = get(handles.mainfig,'userdata');                              %Grab the run variable from the 'UserData' property on the main figure.
    end
    poke_response = (now-trial_start);                                      %Save the nosepoke response time.
        
    %Punish for an abort, or feed for a hit for Go/NoGo tasks.
%     disp(['Actual nosepoke response: ' num2str(tc*poke_response) ' s']);
    if run == 1 && poke_response < minpoke                                  %If the rat didn't hold until the minimum nosepoke response time...                                                    
        handles.ardy.enable(0);                                             %Immediately stop the odor sequence.
        handles.ardy.lights(0);                                             %Turn off the cages lights.
        time_out = now + handles.stage(s).time_out/tc;                      %Set the time-out duration.
        outcome = 'Abort';                                                  %Label the outcome as an abort.
    elseif run == 1 && poke_response < maxpoke && ...
            (strcmpi(task_type,'Go/NoGo') || association == 1)              %If the task is a Go/NoGo task and the rat responded within the response window...
        a = find(target_feeder == 'RL');                                    %Find the index for the correct feeder side.
        if ~isempty(a)                                                      %If the target feeder isn't none...
            handles.ardy.feed(a);                                           %#ok<FNDSB> Feed to the appropriate side.
            feedings = feedings + 1;                                        %Increment the feedings counter.
            line(tc*poke_response*[1,1],[-0.67,0.5],'color',[0 0.5 0],...
                'linewidth',2);                                              %Plot a line to show the current position in the odor sequence.
            text(tc*poke_response,-0.085,'REWARD','fontsize',8,...
                'color',[0 0.5 0],'margin',5,'rotation',90,...
                'edgecolor',[0 0.5 0],'backgroundcolor','w',...
                    'verticalalignment','middle',...
                    'horizontalalignment','center');                        %Create text to show when the rat was fed.
            if strcmpi(task_type,'Go/NoGo')                                 %If the task is a Go/NoGo task...
                outcome = 'Hit';                                            %Label the outcome as a hit.
            end
        elseif strcmpi(task_type,'Go/NoGo')                                 %Otherwise, if there was no target feeder and this is a Go/NoGo task...
            handles.ardy.enable(0);                                         %Immediately stop the odor sequence.
            handles.ardy.lights(0);                                         %Turn off the cages lights.
            time_out = now + handles.stage(s).time_out/tc;                  %Set the time-out duration.
            outcome = 'False Alarm';                                        %Label the outcome as a false alarm.
        end
    elseif run == 1 && poke_response > maxpoke                              %If the rat didn't exit the center nosepoke within the response window...
        if strcmpi(task_type,'Go/NoGo') && catch_trial == 1                 %If the trial was a catch trial and the task is a Go/NoGo task...
            outcome = 'Correct Rejection';                                  %Label the outcome as a correct rejection.
            time_out = now;                                                 %Set the time_out to the current time to stop the loop.
            handles.ardy.enable(0);                                         %Immediately stop the odor sequence.
        else                                                                %Otherwise, if the trial wasn't a catch trial.
            handles.ardy.enable(0);                                         %Immediately stop the odor sequence.
            handles.ardy.lights(0);                                         %Turn off the cages lights.
            time_out = now + handles.stage(s).time_out/tc;                  %Set the time-out duration.
            if strcmpi(task_type,'Go/NoGo')                                 %If the task is a Go/NoGo task...
                outcome = 'Miss';                                           %Label the outcome as a miss.
            end
        end
    end
        
    %If the rat didn't abort, wait for the rat to move to a feeder...
    while run == 1 && time_out == 0 && (now-trial_start) < maxfeed          %Loop until the rat picks a feeder or the end of the maximum feeder response time...
        pause(0.001);                                                       %Pause for 1 millisecond to keep from maxing out the processor.
        states = CheckPokes(handles.ardy);                                  %Check the state of the nosepoke sensors.
        for i = 1:3                                                         %Step through the nosepoke sensors.
            if ~isnan(states(i))                                            %If a value was read for the nosepoke...
                temp = (1-states(i))*[0.7 0.7 0.7] + states(i)*[1 0 0];     %Create a color value that varies from gray to red.
                set(handles.ir_circle(i),'facecolor',temp);                 %Shade the indicators circle on the main plot relative to the signal value.
            end
        end
        if states(1) >= 0.5                                                 %If a poke is detected on the left feeder...
            visited_feeder = 'L';                                           %Set the visited feeder to left.
            time_out = now;                                                 %Set the time_out to the current time to stop the loop.
        elseif states(3) >= 0.5                                             %If a poke is detected on the right feeder...
            visited_feeder = 'R';                                           %Set the visited feeder to right.
            time_out = now;                                                 %Set the time_out to the current time to stop the loop.
        end        
        set(handles.timetxt,'string',...
            ['Session Time: ' datestr(now-session_start,13)]);              %Update the session timer text object.
        set(handles.rat_line,'xdata',[1,1]*tc*(now-trial_start));           %Adjust the position of the current time indicator line.
        run = get(handles.mainfig,'userdata');                              %Grab the run variable from the 'UserData' property on the main figure.
    end
    feed_response = (now-trial_start);                                      %Save the feeder response time.
    
    if strcmpi(task_type,'2AFC') && visited_feeder ~= 'N'                   %If the task is a 2AFC task and the rat went to a feeder...
        if target_feeder == visited_feeder                                  %If the rat went to the correct feeder...
            if association == 0                                             %If this isn't an association stage...
                a = find(target_feeder == 'RL');                            %Find the index for the correct feeder side.
                handles.ardy.feed(a);                                       %#ok<FNDSB> Feed to the appropriate side.
                feedings = feedings + 1;                                    %Increment the feedings counter.
                line(tc*poke_response*[0,0],[-0.67,0.5],...
                    'color',[0 0.5 0],'linewidth',2);                       %Plot a line to show the current position in the odor sequence.
                text(tc*poke_response,-0.085,'REWARD','fontsize',8,...
                    'color',[0 0.5 0],'margin',2,'rotation',90,...
                    'edgecolor',[0 0.5 0],'backgroundcolor','w',...
                    'verticalalignment','middle',...
                    'horizontalalignment','center');                        %Create text to show when the rat was fed.
            end
            if target_feeder == 'R'                                         %If the target feeder was the right feeder...
                outcome = 'Hit';                                            %Label the outcome as a miss.
            else                                                            %Otherwise, if the target feeder was the left feeder...
                outcome = 'Correct Rejection';                              %Label the outcome as a correct rejection.
            end
        else                                                                %Otherwise, if the rat went to the incorrect feeder...
            handles.ardy.enable(0);                                         %Immediately stop the odor sequence.
            handles.ardy.lights(0);                                         %Turn off the cages lights.
            time_out = now + handles.stage(s).time_out/tc;                  %Set the time-out duration.
            if target_feeder == 'R'                                         %If the target feeder was the right feeder...
                outcome = 'Miss';                                           %Label the outcome as a miss.
            else                                                            %Otherwise, if the target feeder was the left feeder...
                outcome = 'False Alarm';                                    %Label the outcome as a false alarm.
            end
        end
    elseif strcmpi(task_type,'2AFC')                                        %Otherwise, if the task is a 2AFC task and the rat didn't go to a feeder...
        handles.ardy.enable(0);                                             %Immediately stop the odor sequence.
        handles.ardy.lights(0);                                             %Turn off the cages lights.
    end
    
    %If the user didn't stop or pause the session, write the trial data to file.
    if run == 1                                                             %If the user hasn't stopped or paused the session...
        temp = num2str(seq,'%1.0f-');                                       %Convert the sequence to a string.
        temp(temp == ' ') = [];                                             %Kick out all spaces from the string.
        for f = [fid,1]                                                     %Print the text to the file and the command line.
            fprintf(f,'%1.0f\t',trial);                                     %Write the trial number (column #1).
            fprintf(f,'%s\t',datestr(trial_start,13));                      %Write the trial start time (column #2).
            fprintf(f,'%s\t',temp(1:end-1));                                %Write the valve sequence (column #3).
            fprintf(f,'%s\t',outcome(1));                                   %Write the trial outcome (column #4).
            fprintf(f,'%s\t',target_feeder);                                %Write the target feeder (column #5).
            fprintf(f,'%s\t',visited_feeder);                               %Write the visited feeder (column #6).
            fprintf(f,'%1.2f\t',dur);                                       %Write the odor duration (column #7).
            fprintf(f,'%1.2f\t',isi);                                       %Write the inter-odor interval (column #8).
            if poke_response < maxpoke                                      %If the rat reacted before the end of the nosepoke response window...
                fprintf(f,'%1.2f\t',(poke_response*tc)-holdtime);           %Write the nosepoke response time (column #9).
            else                                                            %Otherwise, if the rat didn't response before the end of the nosepoke response window...
                fprintf(f,'%s\t','-');                                      %Write a dash in place of the nosepoke response time (column #9).
            end
            if feed_response < maxfeed && visited_feeder ~= 'N'             %If the rat went to a feeder before the end of the feeder response window...
                fprintf(f,'%1.2f\n',(feed_response*tc)-holdtime);           %Write the nosepoke response time (column #10).
            else                                                            %Otherwise, if the rat didn't go to a feeder...
                fprintf(f,'%s\n','-');                                      %Write a dash in place of the nosepoke response time (column #10).
            end
        end
        Replace_Msg(handles.msgbox,[datestr(now,13) ' - Trial ' ...
            num2str(trial) ' - Sequence: ' temp(1:end-1) ', '...
            outcome ', ' num2str(feedings) ' feedings.']);                  %Show the user the trial outcome in the messagebox.
        hits(1) = hits(1) + any(outcome(1) == 'HC');                        %Increment the hits/correct rejection counter.
        hits(2) = hits(2) + any(outcome(1) == 'HMFC');                      %Increment the completed trials counter.

    %If the user paused the session, wait for the user to unpause or stop the session.
    elseif run == 2                                                         %If the user has paused the session...
        trial = trial - 1;                                                  %Subtract one from the trial counter.
        temp = [datestr(now,13)  ' - Session paused.'];                     %Make a string to indicate that the session is paused.
        if trial_start == 0                                                 %If a trial wasn't initiated...
            Add_Msg(handles.msgbox,temp);                                   %Show the user that the session is paused in a new line.
        else                                                                %Otherwise, if the pause happened during a trial...
            Replace_Msg(handles.msgbox,temp);                               %Overwrite the previous line to show that the session is paused.
        end
        Add_Msg(handles.msgbox,[datestr(now,13)  ' - Session paused.']);    %Show the user that the session has been paused.
        set(handles.mainfig,'currentaxes',handles.axes);                    %Set the current axes to the GUI axes.
        temp = text(mean(xlim),mean(ylim),'Paused','margin',5,...
            'fontsize',20,'fontweight','bold','backgroundcolor','y',...
            'edgecolor','k','horizontalalignment','center',...
            'verticalalignment','middle');                                  %Create a label to show that the session is paused.
        while run == 2                                                      %Loop until the user unpauses or stops the session.
            run = get(handles.mainfig,'userdata');                          %Grab the run variable from the 'UserData' property on the main figure.
            pause(0.05);                                                    %Pause for 50 milliseconds to keep from maxing out the processor.
        end
        delete(temp);                                                       %Delete the pause label.
        
    %If the user pressed the manual feed button, trigger a feeding.
    elseif run == 3                                                         %If the user manually fed the rat...
        handles.ardy.feed(2);                                               %Trigger feeding on the Arduino.
        feedings = feedings + 1;                                            %Increment the feedings counter.
        trial = trial - 1;                                                  %Subtract one from the trial counter.
        temp = [datestr(now,13) ' - Manual Feeding, ' num2str(feedings)...
            ' feedings.'];                                                  %Make a string to indicate a manual feeding.
        if trial_start == 0                                                 %If a trial wasn't initiated...
            Add_Msg(handles.msgbox,temp);                                   %Show the user that a manual feeding was triggered in a new line.
        else                                                                %Otherwise, if the manual feed happened during a trial...
            Replace_Msg(handles.msgbox,temp);                               %Overwrite the previous line to show that a manual feeding was triggered.
        end
        set(handles.mainfig,'userdata',1);                                  %Reset the run variable in the main figure's 'UserData' property.
    end
    run = get(handles.mainfig,'userdata');                                  %Grab the run variable from the 'UserData' property on the main figure.
    
end
fclose(fid);                                                                %Close the session data file.
handles.ardy.clear();                                                       %Clear any residual values from the serial line.
set(handles.startbutton,'string','START','foregroundcolor',[0 0.5 0]);      %Change the string on the Start/Stop button to make it say 'START'.
set(handles.pausebutton,'enable','off');                                    %Disable the pause button.
set(handles.feedbutton,'enable','off');                                     %Disable the manual feed button.
set(handles.axes,'color','w');                                              %Color the axes gray to indicate the house lights are off.
set(handles.lbltxt,'backgroundcolor','w');                                  %Color the background of the IR sensor indicators label white as well.
if ishandle(warn_txt)                                                       %If any warning text is showing...
    delete(warn_txt);                                                       %Delete the warning text object.
end
Add_Msg(handles.msgbox,[datestr(now,13) ' - Session ended.']);              %Show the user that the session has ended.
Enable_All(handles,'on');                                                   %Enable all of the uicontrols.
Load_Stage(handles);                                                        %Load the parameters for this stage.


%% This function checks the state of the nosepoke signals.
function state = CheckPokes(ardy,varargin)
if nargin == 1                                                              %If there's no optional input argument...
    n = 1:3;                                                                %Check all three nosepokes...
else                                                                        %Otherwise...
    n = varargin{1};                                                        %Check the specified nosepoke.
end
state = nan(1,3);                                                           %Create a matrix to hold the state of the nosepoke IR sensors.
for i = n                                                                   %Step through the specified nosepokes.
    temp = ardy.analog_ir(i);                                               %Read in the analog state of the infrared sensor.
    if ~isempty(temp)                                                       %If a value was returned by the sensor call...
        state(i) = temp/1023;                                               %Save the sensor state, scaled from 0-1.
    end
end
state = state(n);                                                           %Return only the specified nosepoke states.


%% This function loads the stage parameters when a stage is selected.
function Load_Stage(handles)
run = get(handles.mainfig,'userdata');                                      %Grab the run variable from the 'UserData' property on the main figure.
if run == -1                                                                %If the GUI is in idle mode...
    set(handles.mainfig,'userdata',0);                                      %Set the run variable in the main figure's 'UserData' property to 0 to stop idling.
    pause(0.1);                                                             %Pause for 100 milliseconds.
end
s = handles.cur_stage;                                                      %Save the current stage index in an easier-to-work-with variable.
seq = [ones(1,round(mean([handles.stage(s).min_num_dist,...
    handles.stage(s).max_num_dist]))), 2];                                  %Create a general odor sequence.
txt = [handles.stage(s).description ' Trial Timing'];                       %Create a label for the plot.
a = handles.stage(s).min_num_dist + 1;                                      %Find the minimum number of distractors.
a = [a, a(end)*ones(1,100-length(a))];                                      %Make minimum number of distractors plot data at least 100 trials long.
b = handles.stage(s).max_num_dist + 1;                                      %Find the minimum number of distractors.
b = [b, b(end)*ones(1,100-length(b))];                                      %Make maximum number of distractors plot data at least 100 trials long.
plotdata = round([1:100; a(1:100); b(1:100)]');                             %Create plot data showing the minimum and maximum number of odors.
plotmax = b(end);
handles = Plot_Sequence(seq,txt,plotdata,plotmax,'Trial','# of Odors',...
    [0 0.5 0],handles);                                                     %Call the subfunction to plot the stage diagram.
set(handles.axes,'color','w');                                              %Color the axes gray to indicate the house lights are off.
guidata(handles.mainfig,handles);                                           %Pin the handles structure to the main figure.
Enable_All(handles,'on');                                                   %Enable all of the uicontrols.
ScanLoop(handles);                                                          %Start the IR-scanning loop.


%% This function plots the odor sequence diagram.
function handles = Plot_Sequence(seq,txt,pdata,pmax,xdim,ydim,pc,handles)
s = handles.cur_stage;                                                      %Save the current stage index in an easier-to-work-with variable.
dur = handles.stage(s).odor_dur;                                            %Save the current odor duration in an easier-to-work-with variable.
isi = handles.stage(s).isi;                                                 %Save the current odor inter-odor interval in an easier-to-work-with variable.
cla(handles.axes);                                                          %Clear the GUI's main axes.
hold on;                                                                    %Hold the axes for multiple plots.
colors = lines(length(handles.odors));                                      %Create unique colors for each valve region.
colors(colors~=1) = colors(colors~=1) + 0.5*(1-colors(colors~=1));          %Lighten up all of the valve colors.
x = 0;                                                                      %Keep track of the current x coordinate.
min_y = 0;                                                                  %Keep track of the bottom edge of the text labels.
line([0,0],[-0.67,0.5],'color','k','linewidth',2);                          %Plot a line to show the trial start.
for i = 1:length(seq)                                                       %Step through each odor in the sequence.
    if i == 1 && handles.stage(s).delay > 0                                 %If this is the first odor of the sequence...
        line([x, x + handles.stage(s).delay],[0,0],'color','k',...
            'linewidth',2,'parent',handles.axes);                           %Plot a line through the onset delay.
        x = x + handles.stage(s).delay;                                     %Add the onset delay to the current x coordinate.
    elseif i > 1 && isi > 0                                                 %Otherwise, if this isn't the first odor of the sequence.
        line([x, x + isi],[0,0],'color','k',...
            'linewidth',2,'parent',handles.axes);                           %Plot a line through the inter-odor interval.
        x = x + isi;                                                        %Add the inter-odor interval to the current x coordinate.
    end
    rectangle('parent',handles.axes,'linewidth',2,...
        'position',[x,-0.5,dur,1],'edgecolor','k',...
        'facecolor',colors(seq(i),:));                                      %Plot a rectangle to color each odor.
    text(x + dur/2,0,num2str(seq(i)),'parent',handles.axes,...
        'verticalalignment','middle','horizontalalignment','center',...
        'fontweight','bold','fontsize',12);                                 %Label each odor with it's valve number.
    x = x + dur;                                                            %Add the odor duration to the current x coordinate.
end
line((x-dur+handles.stage(s).min_poke_response)*[1,1],[-0.67,0.5],...
    'color','k','linestyle',':','linewidth',2);                             %Plot a line to show the minimum nosepoke response.
text(x-dur+handles.stage(s).min_poke_response,-0.65,'P_{min}',...
    'parent',handles.axes,'verticalalignment','bottom',...
    'horizontalalignment','left','fontweight','bold','fontsize',9,...
    'rotation',90);                                                         %Label the minimum feeder response time.
line((x-dur+handles.stage(s).max_poke_response)*[1,1],[-0.67,0.5],...
    'color','k','linestyle',':','linewidth',2);                             %Plot a line to show the maximum nosepoke response.
text(x-dur+handles.stage(s).max_poke_response,-0.65,'P_{max}',...
    'parent',handles.axes,'verticalalignment','top',...
    'horizontalalignment','left','fontweight','bold','fontsize',9,...
    'rotation',90);                                                         %Label the minimum feeder response time.
if handles.stage(s).max_feed_response > dur                                 %If the maximum feeder response time is less than the odor duration.
    line([x, x - dur + handles.stage(s).max_feed_response],[0,0],...
        'color','k','linewidth',2,'parent',handles.axes);                   %Plot a line through the inter-odor interval.
    x = x - dur + handles.stage(s).max_feed_response;                       %Add the odor duration to the current x coordinate.
end
line(x*[1,1],[-0.67,0.5],'color','k','linestyle',':','linewidth',2);        %Plot a line to show the maximum nosepoke response.
text(x,-0.65,'F_{max}','parent',handles.axes,...
    'verticalalignment','bottom','horizontalalignment','left',...
    'fontweight','bold','fontsize',9,'rotation',90);                        %Label the maximum feeder response time.
line([0,x],[-0.67,-0.67],'color','k','linewidth',2);                        %Plot a line to show the time axis.
a = ceil(x/10);                                                             %Find spacing for approximately 10 ticks along the time axis.
for i = 0:a:x                                                               %Step through the time ticks.
    line([i,i],-0.67+[-0.02,0.02],'color','k','linewidth',2);               %Draw tick lines on the time axis.
    t = text(i,-0.67-0.02,num2str(i),'horizontalalignment','center',...
        'verticalalignment','top','fontsize',9,'fontweight','bold');        %Label each tick line.
    t = get(t,'extent');                                                    %Grab the size of the text label.
    min_y = min([min_y, t(2)]);                                             %Save the bottom edge of the text label.
end
t = text(x/2,min_y,'time (s)','horizontalalignment','center',...
    'verticalalignment','top','fontsize',9,'fontweight','bold');            %Label the time axis.
t = get(t,'extent');                                                        %Grab the size of the text label.
min_y = t(2);                                                               %Save the bottom edge of the text label.
xlim([-0.03*x,1.03*x]);                                                     %Set the x-axis limits.
t = 0.02*(3 - min_y);                                                       %Calculate a border size for the y-axis limits.
ylim([min_y-t, 3 + t]);                                                     %Set the y-axis limits.
handles.trial_txt = text(0,0.53,txt,'horizontalalignment','left',...
    'verticalalignment','bottom','fontsize',9,'fontweight','bold');         %Label the trial plot.
handles.rat_line = line([0,0],[-0.67,0.5],'color','k','linestyle',...
    ':','linewidth',2);                                                     %Plot a line to show the current position in the odor sequence.
xy = [0  0.3 0.3 0 0; 0.9 0.9 1.8 1.8 0.9]';                                %Create basic rectangle coordinates.
line(x*xy(:,1),xy(:,2),'color','k','linewidth',2);                          %Plot a box around the IR sensor indicators.
handles.lbltxt = text(x*0.3/2,1.8,'IR Sensors',...
    'horizontalalignment','center','verticalalignment','middle',...
    'fontsize',8,'fontweight','bold','backgroundcolor','w','margin',2);     %Label the IR sensor indicators.
a = {'LEFT','CENTER','RIGHT'};                                              %Create labels for the IR sensors.
xy = [sin(0:pi/100:2*pi)',cos(0:pi/100:2*pi)'];                             %Create basic circle coordinates.
temp = get(handles.axes,'position');                                        %Grab the position of the axes.
xy(:,2) = 0.35*xy(:,2);                                                     %Scale the circle y-coordinates.
xy(:,1) = 0.35*(range(xlim)/range(ylim))*(temp(4)/temp(3))*xy(:,1);         %Scale the circle x-coordinates.
for i = 1:3                                                                 %Step through the three IR sensors.
    handles.ir_circle(i) =  fill((i-0.5)*x*0.1+xy(:,1),...
        1.3+xy(:,2),[0.7 0.7 0.7],'linewidth',2);                           %Create a circle to show each IR sensor.
    text((i-0.5)*x*0.1,1.3,a{i},...
        'verticalalignment','middle','horizontalalignment','center',...
        'fontsize',7,'fontweight','bold');                                  %Make a text label for each IR sensor.
end
xy = [0  0.3 0.3 0 0; 2.0 2.0 2.4 2.4 2.0]';                                %Create basic rectangle coordinates.
line(x*xy(:,1),xy(:,2),'color','k','linewidth',2);                          %Plot a box around the session time label.
handles.timetxt = text(x*0.3/2,2.2,'Session Time - 00:00',...
    'horizontalalignment','center','verticalalignment','middle',...
    'fontsize',10,'fontweight','bold');                                     %Label the session time.
xy = [0  0.3 0.3 0 0; 2.5 2.5 2.9 2.9 2.5]';                                %Create basic rectangle coordinates.
line(x*xy(:,1),xy(:,2),'color','k','linewidth',2);                          %Plot a box around the hit rate label.
handles.hittxt = text(x*0.3/2,2.7,'Hit Rate - 0/0 - 0%',...
    'horizontalalignment','center','verticalalignment','middle',...
    'fontsize',10,'fontweight','bold');                                     %Label the hit rate.
t = {[0,0],[],[]};                                                          %Create a cell array to hold text label handles.
a = zeros(1,5);                                                             %Make a matrix to hold the x-coordinates of the text labels.
a(1) = 0.32*x;                                                              %Set the left-hand edge of the y-axis label 
b = zeros(1,5);                                                             %Make a matrix to hold the y-coordinates of the text labels.
b(1) = 0.9;                                                                 %Set the bottom edge of the x-axis label 
t{1}(1) = text(a(1),b(1),ydim,'horizontalalignment','center',...
    'verticalalignment','top','fontsize',9,'fontweight','bold',...
    'rotation',90);                                                         %Label the y-axis of the plot data.
temp = get(t{1}(1),'extent');                                               %Grab the size of the y-axis text label.
a(2) = temp(1)+1.02*temp(3);                                                %Find the right-hand edge of the y-axis text label.
t{1}(2) = text(a(1),b(1),xdim,'horizontalalignment','center',...
    'verticalalignment','bottom','fontsize',9,'fontweight','bold');         %Label the x-axis of the plot data.
temp = get(t{1}(2),'extent');                                               %Grab the size of the x-axis text label.
b(2) = temp(2)+1.02*temp(4);                                                %Find the top edge of the x-axis text label.
if pmax == 1                                                                %If the plot maximum is 1...
    ytic = 0:0.2:1;                                                         %Create the y-axis ticks.
else                                                                        %Otherwise...
    ytic = round(pmax/5);                                                   %Find spacing for approximately 5 ticks along the y-axis.
    ytic = 0:ytic:pmax;                                                     %Create the y-axis tick spacing.
end
t{2} = zeros(1,length(ytic));                                               %Resize the second cell of the text handle cell array.
a(3) = Inf;                                                                 %Set the third text x-coordinate to infinity to find the minimum
for i = 1:length(ytic)                                                      %Step through the y-axis ticks.
    t{2}(i) = text(a(2),b(2),num2str(ytic(i)),...
        'horizontalalignment','left','verticalalignment','middle',...
        'fontsize',8,'fontweight','bold');                                  %Label each tick line.
    temp = get(t{2}(i),'extent');                                           %Grab the size of each text label.
    a(3) = min([a(3),temp(1)]);                                             %Find the left-most edge of the text labels.
    a(4) = max([a(4); temp(3)]);                                            %Find the longest text label.
end
a(5) = a(3) + a(4);                                                         %Adjust the position of the right-hand text label edge.
a(4) = a(3) + 1.1*a(4);                                                     %Adjust the position of the right-hand axes edge.
xtic = range(pdata(:,1))/10;                                                %Find spacing for approximately 10 ticks along the x-axis.
if range(pdata(:,1)) > 10                                                   %If the x-coordinates have a range greater than 10...
    xtic = round(xtic);                                                     %Round the x-tick spacing to the nearest whole number.
else                                                                        %Otherwise...
    xtic = roundn(xtic,-2);                                                 %Round the x-tick spacing to the nearest hundredth.
end
xtic = 0:xtic:pdata(end,1);                                                 %Create the x-axis tick spacing.
t{3} = zeros(1,length(xtic));                                               %Resize the second cell of the text handle cell array.
b(3) = Inf;                                                                 %Set the third text y-coordinate to infinity to find the minimum
for i = 1:length(xtic)                                                      %Step through the x-axis ticks.
    t{3}(i) = text(a(2),b(2),num2str(xtic(i)),...
        'horizontalalignment','center','verticalalignment','bottom',...
        'fontsize',8,'fontweight','bold');                                  %Label each tick line.
    temp = get(t{3}(i),'extent');                                           %Grab the size of each text label.
    b(3) = min([b(3),temp(2)]);                                             %Find the bottom-most edge of the text labels.
    b(4) = max([b(4); temp(4)]);                                            %Find the tallest text label.
end
b(5) = b(3) + b(4);                                                         %Adjust the position of the top text label edge.
b(4) = b(3) + 1.1*b(4);                                                     %Adjust the position of the top axes edge.
p = [a(4) b(4) x-a(4) 2.9-b(4)];                                            %Set the plot boundaries.
line([p([1,1]),sum(p([1,3]))],[sum(p([2,4])),p([2,2])],'color','k',...
    'linewidth',2);                                                         %Plot lines to show the axes edges.
set(t{1}(1),'position',[a(1),p(2)+p(4)/2]);                                 %Adjust the y-axis label position.
set(t{1}(2),'position',[p(1)+p(3)/2,b(1)]);                                 %Adjust the x-axis label position.
for i = 1:length(ytic)                                                      %Step through the y-axis ticks.
    set(t{2}(i),'position',[a(5),ytic(i)*p(4)/pmax+p(2)],...
        'horizontalalignment','right');                                     %Move the y-axis ticks to their correct places.
    line([p(1),a(5)],(ytic(i)*p(4)/pmax+p(2))*[1,1],'linewidth',2,...
        'color','k');                                                       %Plot a line at each tick.
end
for i = 1:length(xtic)                                                      %Step through thex-axis ticks.
    set(t{3}(i),'position',[xtic(i)*p(3)/pdata(end,1)+p(1),b(5)],...
        'verticalalignment','top');                                         %Move the x-axis ticks to their correct places.
    line((xtic(i)*p(3)/pdata(end,1)+p(1))*[1,1],[p(2),b(5)],...
        'linewidth',2,'color','k');                                         %Plot a line at each tick.
end
x = p(1)+p(3)*([pdata(:,1); flipud(pdata(:,1))]-pdata(1,1))/pdata(end,1);   %Set the x-coordinates for the following fill object.
y = p(2)+p(4)*[pdata(:,2); flipud(pdata(:,3))]/pmax;                        %Set the y-coordinates for the following fill object.
if range(y) == 0                                                            %If there's no variation in the y-coordinates...
    line(x,y,'color',pc,'linewidth',2);                                     %Show the plot data as a thick, colored line.
else                                                                        %Otherwise, if there is variation in the y-coordinates...
    fill(x,y,pc,'linewidth',2,'edgecolor','k');                             %Show the plot data as a filled polygon with black edges.
end
hold off;                                                                   %Release the plot hold.
drawnow;                                                                    %Update the odor sequence plot immediately.



%% This function is called when the user hits the Start/Stop button.
function StartStop(hObject,~)
handles = guidata(hObject);                                                 %Grab the handles structure from the GUI.
run = get(handles.mainfig,'userdata');                                      %Grab the run variable from the main figure's 'UserData' property.
if run > 0                                                                  %If a session is currently running...
    set(handles.mainfig,'userdata',0);                                      %Set the run variable in the main figure's 'UserData' property to 0 to stop the session.
else                                                                        %Otherwise, if the program is currently idling...
    set(handles.startbutton,'string','STOP','foregroundcolor',[0.5 0 0]);   %Change the string on the Start/Stop button to make it say 'STOP'.
    BehaviorLoop(handles);                                                  %Start the main behavior loop.
end


%% This function is called when the user hits the Pause button.
function PauseSession(hObject,eventdata)
handles = guidata(hObject);                                                 %Grab the handles structure from the GUI.
run = get(handles.mainfig,'userdata');                                      %Grab the run variable from the main figure's 'UserData' property.
if run == 1                                                                 %If a session isn't currently paused...
    set(handles.pausebutton,'string','UNPAUSE');                            %Change the string on the pause button to make it say 'UNPAUSE'.
    set(handles.mainfig,'userdata',2);                                      %Set the run variable in the main figure's 'UserData' property to 2 to stop the session.
else                                                                        %Otherwise, if the program is currently idling...
    set(handles.pausebutton,'string','PAUSE');                              %Change the string on the pause button to make it say 'PAUSE'.
    set(handles.mainfig,'userdata',1);                                      %Set the run variable in the main figure's 'UserData' property to 1 to stop the session.
end


%% This function is called when the user hits the Pause button.
function ManualFeed(hObject,eventdata)
handles = guidata(hObject);                                                 %Grab the handles structure from the GUI.
set(handles.mainfig,'userdata',3);                                          %Set the run variable in the main figure's 'UserData' property to 3 to trigger a manual feeding.


%% This function is called when the user attempts to close the GUI.
function CloseProgram(hObject,eventdata)
handles = guidata(hObject);                                                 %Grab the handles structure from the GUI.
set(handles.mainfig,'userdata',-10);                                        %Set the run variable in the main figure's 'UserData' property to -10.
temp = zeros(1,24);                                                         %Create a matrix to check to see if the user changed any odor names.
for i = 1:24                                                                %Step through each of the valves.
    if ~isempty(handles.odors{i})                                           %If there's an odor entered for this valve...
        temp(i) = 1;                                                        %Mark the valve as labeled.
    end
end
desktop_path = fullfile(getenv('USERPROFILE'), 'Desktop', 'Olf_Behavior');  %Grab the user's desktop path.
if any(temp == 1)                                                           %If any of the valves is labeled...
    valve_file = [desktop_path '\' handles.ardy.port() ...
        '_Odor_Valve_List.txt'];                                            %Set the filename of the text file containing the odor valve pairings.
	fid = fopen(valve_file,'wt');                                           %Open a new text file to recieve session information.
    for i = 1:24                                                            %Step through each of the valves.
        fprintf(fid,'%s ',['Valve ' num2str(i) ':']);                       %Write a label for the valve number.
        if ~isempty(handles.odors{i})                                       %If there's an odor entered for this valve...
            fprintf(fid,'%s\n',handles.odors{i});                           %Write the odor number.
        else                                                                %Otherwise...
            fprintf(fid,'%s\n',['Unknown Odor ' char(64+i)]);               %Write the booth number.
        end
    end
    fclose(fid);                                                            %Close the text file.
end
pause(1);                                                                   %Pause for 1 second to give any loops a chance to wrap up.
delete(handles.ardy.serialcon);                                             %Delete the serial connection to the Arduino.
delete(handles.mainfig);                                                    %Delete the main figure.


%% This function executes when the user selects a stage from the stage pop-up menu.
function ChooseStage(hObject,eventdata)           
handles = guidata(hObject);                                                 %Grab the handles structure from the GUI.
i = get(hObject,'value');                                                   %Grab the value of the pop-up menu.
if i ~= handles.cur_stage                                                   %If the selected stage is different from the current stage.
    handles.cur_stage = i;                                                  %Set the current stage to the selected stage.
    Add_Msg(handles.msgbox,['-Current stage is ' ...
        handles.stage(handles.cur_stage).description '.']);                 %Show in the messagebox that the stage was changed.
    Load_Stage(handles);                                                    %Load the new stage parameters.
end


%% This function executes when the user enters a rat's name in the editbox
function EditRat(hObject,eventdata)           
handles = guidata(hObject);                                                 %Grab the handles structure from the GUI.
temp = get(hObject,'string');                                               %Grab the string from the rat name editbox.
for c = '/\?%*:|"<>. '                                                      %Step through all reserved characters.
    temp(temp == c) = [];                                                   %Kick out any reserved characters from the rat name.
end
if ~isempty(temp) && ~strcmpi(temp,handles.ratname)                         %If the rat's name was changed.
    handles.ratname = upper(temp);                                          %Save the new rat name in the handles structure.
    Add_Msg(handles.msgbox,['-Current rat is ' handles.ratname '.']);       %Show in the messagebox that the rat name was changed.
    guidata(handles.mainfig,handles);                                       %Pin the handles structure to the main figure.
end
set(handles.editrat,'string',handles.ratname);                              %Reset the rat name in the rat name editbox.
guidata(handles.mainfig,handles);                                           %Pin the handles structure to the main figure.
Enable_All(handles,'on');                                                   %Enable all of the uicontrols.


%% This function executes when the user enters a rat's name in the editbox
function EditNotes(hObject,eventdata)           
handles = guidata(hObject);                                                 %Grab the handles structure from the GUI.
temp = get(hObject,'string');                                               %Grab the string from the notes editbox.
if ~strcmpi(temp,handles.notes)                                             %If the filename notes were changed.
    handles.notes = temp;                                                   %Save the new notes in the handles structure.
    Add_Msg(handles.msgbox,['-"' handles.notes ...
        '" will be written as a note in the text file.']);                   %Show in the messagebox that the notes were changed.
    guidata(handles.mainfig,handles);                                       %Pin the handles structure to the main figure.
end
set(handles.editnotes,'string',handles.notes);                              %Reset the notes in the notes editbox.
guidata(handles.mainfig,handles);                                           %Pin the handles structure to the main figure.


%% This function executes when the user changes the booth number in the editbox.
function EditBooth(hObject,eventdata)           
handles = guidata(hObject);                                                 %Grab the handles structure from the GUI.
temp = get(hObject,'string');                                               %Grab the string from the booth number editbox.
temp = str2double(temp);                                                    %Convert the string to a number.
if temp > 0 && mod(temp,1) == 0 && temp < 65535                             %If the entered booth number is positive and a whole number...
    handles.booth = temp;                                                   %Save the booth number in the handles structure.
    handles.ardy.set_booth(handles.booth);                                  %Save the booth number on the Arduino.
    Add_Msg(handles.msgbox,['-The booth number is now set to '...
        num2str(temp) '.']);                                                %Show in the messagebox that the booth number was changed.
end
set(handles.editbooth,'string',num2str(handles.booth));                     %Reset the string in the booth number editbox to the current booth number.
guidata(handles.mainfig,handles);                                           %Pin the handles structure to the main figure.


%% This function disables all of the uicontrols during odor presentation.
function Enable_All(handles,on_off)
for i = {'editrat','editbooth','popstage','editnotes','startbutton'}        %Step through all of the uicontrols.
    set(handles.(i{1}),'enable',on_off);                                    %Enable or disable each uicontrol.
end
if isempty(handles.ratname)                                                 %If the user hasn't entered a rat name yet...
    set(handles.startbutton,'enable','off');                                %Disable the start/stop button.
end


%% This function creates the main figure and populates the uicontrols.
function handles = Make_GUI

%% Set the common properties of subsequent uicontrols.
fontsize = 12;                                                              %Set the fontsize for all uicontrols.
uheight = 0.75;                                                             %Set the height of all editboxes and listboxes, in centimeters
label_color = [0.7 0.7 0.9];                                                %Set the color for all labels.

%% Create the main figure.
handles.mainfig = figure('units','centimeters');                            %Make a new figure.
pos = get(handles.mainfig,'position');                                      %Grab the default position of the new figure.
set(handles.mainfig,'units','centimeter',...
    'Position',[pos(1) (pos(2)+pos(4)-12) 15 12],...
    'MenuBar','none',...
    'numbertitle','off',...
    'resize','off',...
    'name','Vulintus Olfactory Behavior');                                  %Set the properties of the main figure.
        
%% Create a panel housing all of the session information uicontrols.
p = uipanel(handles.mainfig,'units','centimeters',...
    'position',[0.1, 10.15, 14.8, 1.75],...
    'fontweight','bold',...
    'fontsize',fontsize,...
    'backgroundcolor',get(handles.mainfig,'color'));                        %Create the panel to hold the session information uicontrols.
h = fliplr({'editrat','editbooth'});                                        %Create the uicontrol handles field names for session information uicontrols
l = fliplr({'Subject:','Booth:'});                                          %Create the labels for the uicontrols' string property.
for i = 1:2                                                                 %Step through the uicontrols.
    handles.label(i) = uicontrol(p,'style','edit',...
        'enable','inactive',...
        'string',l{i},...
        'units','centimeters',...
        'position',[0.05, 0.05*i+uheight*(i-1), 2, uheight],...
        'fontweight','bold',...
        'fontsize',fontsize,...
        'horizontalalignment','right',...
        'backgroundcolor',label_color);                                     %Make a static text label for each uicontrol.
    temp = uicontrol(p,'style','edit',...
        'units','centimeters',...
        'string','-',...
        'position',[2.05, 0.05*i+uheight*(i-1), 3, uheight],...
        'fontweight','bold',...
        'fontsize',fontsize,...
        'horizontalalignment','center',...
        'backgroundcolor','w');                                             %Create an editbox for entering in each parameter.
    handles.(h{i}) = temp;                                                  %Save the uicontrol handle to the specified field in the handles structure.
end
h = fliplr({'popstage','editnotes'});                                       %Create the uicontrol handles field names for session information uicontrols
l = fliplr({'Stage:','Notes:'});                                            %Create the labels for the uicontrols' string property.
for i = 1:2                                                                 %Step through the uicontrols.
    uicontrol(p,'style','edit',...
        'enable','inactive',...
        'string',l{i},...
        'units','centimeters',...
        'position',[5.15,0.05*i+uheight*(i-1),1.5,uheight],...
        'fontweight','bold',...
        'fontsize',fontsize,...
        'horizontalalignment','right',...
        'backgroundcolor',label_color);                                     %Make a static text label for each uicontrol.
    handles.(h{i}) = uicontrol(p,'style','edit',...
        'units','centimeters',...
        'string','-',...
        'position',[6.65, 0.05*i+uheight*(i-1), 8, uheight],...
        'fontweight','bold',...
        'fontsize',fontsize,...
        'horizontalalignment','center',...
        'backgroundcolor','w');                                             %Create an editbox for entering in each parameter.
end
set(handles.popstage,'style','popup');                                      %Make the stage uicontrol a popup menu.

%% Create a panel housing two axes for displaying streaming data and trial results.
p = uipanel(handles.mainfig,'units','centimeters',...
    'position',[0.1, 2.65, 14.8, 7.4],...
    'fontweight','bold',...
    'fontsize',fontsize,...
    'backgroundcolor',get(handles.mainfig,'color'));                        %Create the panel to hold two sets of axes.
handles.axes = axes('parent',p,...
    'units','centimeters',...
    'position',[0.05,0.05,14.6,7.2],...
    'box','on',...
    'xtick',[],...
    'ytick',[]);                                                            %Create the streaming data axes.

%% Create pushbuttons for starting, stopping, pausing, and manually triggering feedings.
handles.feedbutton = uicontrol(handles.mainfig,'style','pushbutton',...
    'string','FEED',...
    'units','centimeters',...
    'position',[0.1, 0.1, 3, 0.8],...
    'fontweight','bold',...
    'fontsize',fontsize,...
    'horizontalalignment','right',...
    'foregroundcolor','k',...
    'enable','off',...
    'backgroundcolor',get(handles.mainfig,'color'));                        %Make a manual feeding pushbutton.
handles.pausebutton = uicontrol(handles.mainfig,'style','pushbutton',...
    'string','PAUSE',...
    'units','centimeters',...
    'position',[0.1, 0.925, 3, 0.8],...
    'fontweight','bold',...
    'fontsize',fontsize,...
    'horizontalalignment','right',...
    'foregroundcolor',[0 0 0.5],...
    'enable','off',...
    'backgroundcolor',get(handles.mainfig,'color'));                        %Make a pause pushbutton.
handles.startbutton = uicontrol(handles.mainfig,'style','pushbutton',...
    'string','START',...
    'units','centimeters',...
    'position',[0.1, 1.75, 3, 0.8],...
    'fontweight','bold',...
    'fontsize',fontsize,...
    'horizontalalignment','right',...
    'foregroundcolor',[0 0.5 0],...
    'backgroundcolor',get(handles.mainfig,'color'));                        %Make a start/stop pushbutton.
    
%% Create a message box to show the user messages about odor presentation.
handles.msgbox = uicontrol(handles.mainfig,'style','listbox',...
    'enable','inactive',...
    'string',{},...
    'units','centimeters',...
    'position',[3.2, 0.1, 11.6, 2.45],...
    'fontweight','bold',...
    'fontsize',10,...
    'min',0,...
    'max',2,...
    'value',[],...
    'backgroundcolor','w');                                                 %Make a listbox for displaying messages to the user.


%% This function clears all messages in the message box.
function Clear_Msg(~,~,listbox)
set(listbox,'string',{},'min',0,'max',0','selectionhighlight','off',...
    'value',[]);                                                            %Clear the messages and set the properties on the listbox to make it look like a simple messagebox.


%% This function updates the messages in the message box.
function Add_Msg(listbox,new_msg)
messages = get(listbox,'string');                                           %Grab the current string in the messagebox.
if isempty(messages)                                                        %If there's no messages yet in the messagebox...
    messages = {};                                                          %Create an empty cell array to hold messages.
elseif ~iscell(messages)                                                    %If the string property isn't yet a cell array...
    messages = {messages};                                                  %Convert the messages to a cell array.
end
messages{end+1} = new_msg;                                                  %Add the new message to the 
set(listbox,'string',messages);                                             %Show that the Arduino connection was successful on the messagebox.
set(listbox,'value',length(messages));                                      %Set the value of the listbox to the newest messages.
drawnow;                                                                    %Update the GUI.
a = get(listbox,'listboxtop');                                              %Grab the top-most value of the listbox.
set(listbox,'min',0,'max',2','selectionhighlight','off','value',[],...
    'listboxtop',a);                                                        %Set the properties on the listbox to make it look like a simple messagebox.


%% This function reads in the stage data from the Excel file.
function stage = StageFileRead(file)
[~,~,xlsdata] = xlsread(file);                                              %Read the contents of the Excel file.
a = ones(size(xlsdata,1),1);                                                %Make a matrix to check all the rows for NaNs.
for i = 1:size(xlsdata,1)                                                   %Step through each row of the spreadsheet.
    for j = 1:size(xlsdata,2)                                               %Step through each column of the spreadsheet.
        if ~isnan(xlsdata{i,j})                                             %If a cell has a non-NaN value...
            a(i) = 0;                                                       %Mark the row as valid.
        end
    end
end
xlsdata(a == 1,:) = [];                                                     %Kick out the all-NaN rows.
fields = {'stage number','number';...
    'description','description';...
    'paradigm','task_type';...
    'targets','targets';...
    'distractors','distractors';...
    'odor duration','odor_dur';...
    'offset-to-onset interstimulus interval','isi';...
    'time out duration','time_out';...
    'minimum nosepoke response limit','min_poke_response';...
    'maximum nosepoke response limit','max_poke_response';...
    'maximum feeder response limit','max_feed_response';...
    'catch trial probability','catch_trial_prob';...
    'reward duration','reward_dur';...
    'minimum # of distractors per trial','min_num_dist';...
    'maximum # of distractors per trial','max_num_dist';...
    '1st odor onset delay','delay'};                                        %List the column headings with their associated stage structure fields.
for c = 1:size(fields,1)                                                    %Step through each column heading.
    a = strncmpi(fields{c,1},xlsdata(1,:),length(fields{c,1}));             %Find the column heading that most closely matches the expected column heading.
    a = find(a == 1,1,'first');                                             %If multiple indices were returned, only grab the first one.
    for i = 2:size(xlsdata,1)                                               %Step through each listed stage.
        temp = xlsdata{i,a};                                                %Grab the entry for this stage.
        if ischar(temp) && ~strcmpi(temp,'-') && ...
                ~any(strncmpi(fields{c,2},{'description','task_type'},...
                length(fields{c,2})))                                       %If the entry is a string and it's not the description column...
            if any(temp == ',')                                             %If there's commans in the string...
                temp = ['[' temp ']'];                                      %Put brackets around the string.
            end
            temp = eval(temp);                                              %Evaluate the string for the entry.
        elseif strcmpi(temp,'-')                                            %If the entry is just a hyphen...
            temp = NaN;                                                     %Set the entry to NaN.
        end
        stage(i-1).(fields{c,2}) = temp;                                    %Save the field value as a string.
    end
end


%% This function pops up a GUI to let the user enter odor names for the valves.
function [odors,changed] = Set_Odor_Names(odors)
changed = 0;                                                                %Start off assuming the user won't change any odor names.
fig = figure('units','centimeters');                                        %Make a new figure.
pos = get(fig,'position');                                                  %Grab the default position of the new figure.
set(fig,'units','centimeter',...
    'Position',[pos(1) 2 10 16],...
    'MenuBar','none',...
    'numbertitle','off',...
    'resize','off',...
    'name','Are These Odor Valve Assignments Correct?');                    %Set the properties of the main figure.
% colors = jet(24);                                                           %Create unique colors for each valve region.
colors = lines(24);                                                         %Create unique colors for each valve region.
colors(colors~=1) = colors(colors~=1) + 0.5*(1-colors(colors~=1));          %Lighten up all of the valve colors.
editodor = zeros(1,24);                                                     %Pre-allocate a matrix to hold editbox handles.
for i = 1:3                                                                 %Step through the odor bays.
    p = uipanel(fig,'position',[0.01, 1-0.31*i, .98, .30],...
        'title',['Odor Bay ' num2str(i)],...
        'fontweight','bold',...
        'fontsize',10,...
        'backgroundcolor',get(fig,'color'));                                %Create the panel to hold the uicontrols for the current odor bay.
    for j = 1:8                                                             %Step through the 8 odors in this bay.
        uicontrol(p,'style','edit',...
            'enable','inactive',...
            'string',['Valve ' num2str(j+8*(i-1)) ': '],...
            'units','normalized',...
            'position',[0.01, 0.01*(9-j) + 0.11375*(8-j), 0.21, 0.11375],...
            'fontweight','bold',...
            'fontsize',10,...
            'horizontalalignment','right',...
            'backgroundcolor',colors(j+8*(i-1),:));                         %Make a static text label for each valve.
        temp = odors{j+8*(i-1)};                                            %Grab the odor name that's already specified.
        if isempty(temp)                                                    %If no odor name was actually specified...
            temp = ['Unknown Odor ' char(64 + j + 8*(i-1))];                %List the valve as having an unknown odor.
        end
        editodor(j+8*(i-1)) = uicontrol(p,'style','edit',...
            'units','normalized',...
            'string',temp,...
            'position',[0.22, 0.01*(9-j) + 0.11375*(8-j), 0.77, 0.11375],...
            'fontsize',10,...
            'horizontalalignment','left',...
            'backgroundcolor','w');                                         %Create an editbox for entering the odor names assigned to each valve.
    end
end
uicontrol(fig,'style','pushbutton',...
    'string','Continue',...
    'units','normalized',...
    'position',[0.01 0.01 0.98 0.05],...
    'fontweight','bold',...
    'fontsize',12,...
    'backgroundcolor',get(fig,'color'),...
    'callback','uiresume(gcbf)');                                           %Make a button for okaying the odors.
uiwait(fig);                                                                %Wait for a response.
if ishandle(fig)                                                            %If the figure's still open.
    for i = 1:24                                                            %Step through each valve.
        temp = get(editodor(i),'string');                                   %Grab the string from each editbox.
        if ~strcmp(temp,odors{i})                                           %If the user changed 
            odors{i} = temp;                                                %Save the new odor name.
            changed = 1;                                                    %Indicate that a change was made.
        end
    end
    delete(fig);                                                            %Delete the figure.
end


%% This function connects to the Arduino and creates a serial connection.
function ardy = ArdyOlfactometer(varargin)

port = instrhwinfo('serial');                                               %Grab information about the available serial ports.
if isempty(port.SerialPorts)                                                %If no serial ports were found, show an error.
    ardy = [];                                                              %Return an empty matrix.
    return                                                                  %Exit the function.
end
port = port.SerialPorts;                                                    %Pair down the list of serial ports to only those available.
busyports = instrfind;                                                      %Grab all the ports currently in use.
if ~isempty(busyports)                                                      %If there are any ports currently in use...
    busyports = {busyports.Port};                                           %Make a list of their port addresses.
    if iscell(busyports{1})                                                 %If there's more than one busy port.
        busyports = busyports{1}';                                          %Kick out the extraneous port name parts.
    end
else                                                                        %Otherwise...
    busyports = {};                                                         %Make an empty list for comparisons.
end
listbox = [];                                                               %Create a matrix to hold a listbox handle, if the user specifies one.
checkreset = 1;                                                             %Make a variable to check whether we should ask the user if a port should be reset.   
if nargin < 1 || ~any(strcmpi('port',varargin(1:2:end)))                    %If the user didn't specify a COM port for the Arduino.
    if length(port) > 1                                                     %If there's more than one serial port available, ask the user which they'd like to use.
        pos = get(0,'ScreenSize');                                          %Grab the screensize.
        pos = [0.4*pos(3),0.3*pos(4),0.2*pos(3),0.4*pos(4)];                %Scale a figure position relative to the screensize.
        fig1 = figure;                                                      %Make a figure to ask the user which serial port they'd like to connect to.
        set(fig1,'Position',pos,'MenuBar','none','name','Select A Serial Port',...
            'numbertitle','off','color','w');                               %Set the properties of the figure.
        for i = 1:length(port)                                              %Step through each available serial port.
            if any(strcmpi(port{i},busyports))                              %If this serial port is busy...
                uicontrol(fig1,'style','pushbutton',...
                    'string',[port{i} ': busy (reset?)'],...
                    'units','normalized',...
                    'position',[.05 .95-i*.9*(1/length(port)) .9 .9*(1/length(port))],...
                    'fontweight','bold',...
                    'fontsize',14,...
                    'callback',...
                    ['guidata(gcbf,' num2str(i) '); uiresume(gcbf);']);     %Make a button for the port showing that it is busy.
            else                                                            %Otherwise...
                uicontrol(fig1,'style','pushbutton',...
                    'string',[port{i} ': available'],...
                    'units','normalized',...
                    'position',[.05 .95-i*.9*(1/length(port)) .9 .9*(1/length(port))],...
                    'fontweight','bold',...
                    'fontsize',14,...
                    'callback',...
                    ['guidata(gcbf,' num2str(i) '); uiresume(gcbf);']);     %Make a button for the port showing that it is available.
            end
        end
        uiwait(fig1);                                                       %Wait for the user to push a button on the pop-up figure.
        if ishandle(fig1)                                                   %If the user didn't close the figure without choosing a port...
            i = guidata(fig1);                                              %Grab the index of chosen port name from the figure.
            port = port{i};                                                 %Set the serial port to that chosen by the user.
            close(fig1);                                                    %Close the figure.
            checkreset = 0;                                                 %Don't ask the user later if they want to reset the chosen port.
        else                                                                %Otherwise, if the user closed the figure without choosing a port...
           port = [];                                                       %Set the chosen port to empty.
        end
    else                                                                    %Otherwise, if there's only one port.
        port = port{1};                                                     %Automatically set the serial port to the only.
    end
end
if nargin > 0                                                               %If the user specified some property values.
    for i = 1:2:length(varargin)                                            %Step through each pair of input arguments.
        if ~ischar(varargin{i}) || ...
                ~any(strcmpi(varargin{i},{'port','listbox'}))               %If the property name is invalid, show an error.
        end
        if length(varargin) < i + 1                                         %If there's no matching property value for the property name, show an error.
            error(['ERROR IN ARDYOLFACTOMETER: No matching property value for ''' varargin{i} '''.']);
        end
        if strcmpi(varargin{i},'port')                                      %If the user specified the COM port...
            if ~ischar(varargin{i+1})                                       %If the entered port isn't a string, show an error.
                error('ERROR IN ARDYOLFACTOMETER: The specified serial port address must be a string, e.g. ''COM8''.');
            end
            if ~any(strcmpi(varargin{1},port))                              %If the specified port doesn't exist on this computer, show an error.
                error(['ERROR IN ARDYOLFACTOMETER: Serial port ''' varargin{1} ''' doesn''t exist on this computer.']);
            end
            port = varargin{i+1};                                           %Set the port to that specified by the user.
        else                                                                %Otherwise, if the user specified a listbox handle.
            listbox = varargin{i+1};                                        %Save the listbox handle to write messages to.
        end
    end        
end
if ~isempty(port) && checkreset && any(strcmpi(port,busyports))             %If that serial port is busy...
    i = questdlg(['Serial port ''' port ''' is busy. Reset and use this port?'],...
        ['Reset ''' port '''?'],'Reset','Cancel','Reset');                   %Ask the user if they want to reset the busy port.
    if strcmpi(i,'Cancel')                                                  %If the user selected "Cancel"...
        port = [];                                                          %...set the selected port to empty.
    end
end
if isempty(port)                                                            %If no port was selected.
    warning('ArdyOlfactometer:NoPortChosen','No serial port chosen for ArdyOlfactometer. Connection to the Arduino was aborted.');    %Show a warning.
    ardy = [];                                                              %Set the function output to empty.
    return;                                                                 %Exit the ArdyOlfactometer function.
end
ardy.port = port;                                                           %Save the port address to the output structure.
if any(strcmpi(port,busyports))                                             %If the specified port is already busy...
    i = find(strcmpi(port,busyports));                                      %Find the index of the specified ports in the list of all busy ports.
    temp = instrfind;                                                       %Grab all the open serial connections.
    fclose(temp(i));                                                        %Close the busy serial connection.
    delete(temp(i));                                                        %Delete the existing serial connection.
end
serialcon = serial(port,'baudrate',115200);                                 %Set up the serial connection on the specified port.
try                                                                         %Try to open the serial port for communication.
    fopen(serialcon);                                                       %Open the serial port.
catch                                                                       %If no connection could be made to the serial port...
    delete(serialcon);                                                      %...delete the serial object...
    error(['ERROR IN ARDYOLFACTOMETER: Could not open a serial connection on port ''' port '''.']);    %...and show an error.
end
message = 'Connecting to the Arduino...';                                   %Create the beginning of message to show the user.
if isempty(listbox)                                                         %If the user didn't specify a listbox...
    pos = get(0,'ScreenSize');                                              %Grab the screensize.
    pos = [0.3*pos(3),0.55*pos(4),0.4*pos(3),0.1*pos(4)];                   %Scale a figure position relative to the screensize.
    fig1 = figure;                                                          %Make a figure to show the progress of the Arduino connection.
    set(fig1,'Position',pos,'MenuBar','none','name','Arduino Connection',...
        'numbertitle','off');                                               %Set the properties of the figure.
    t = uicontrol(fig1,'style','text',...
    'string',message,...
	'units','normalized',...
	'position',[.01 .01 .98 .98],...
    'fontweight','bold',...
    'horizontalalignment','left',...
    'fontsize',14,...
    'backgroundcolor',get(fig1,'color'));                                   %Make a text label to show the Arduino connection status.
else                                                                        %Otherwise, if the user specified a listbox...
    t = 0;                                                                 %Create a dummy handle for the non-existent text label.
    set(listbox,'string',message,'value',1);                                %Show the Arduino connection status in the listbox.
end
tic;                                                                        %Start a timer.
while toc < 10                                                              %Loop for 10 seconds to wait for the Arduino to initialize.
    if serialcon.BytesAvailable > 0                                         %If there's bytes available on the serial line...
        break                                                               %Break out of the waiting loop.
    else                                                                    %Otherwise...
        message(end+1) = '.';                                               %Add a period to the end of the message.
        if ishandle(t) && isempty(listbox)                                  %If the user hasn't closed the figure and hasn't specified a listbox...
            set(t,'string',message);                                        %Update the message in the text label on the figure.
        elseif ~isempty(listbox)                                            %Or, if the user did specify a listbox...
            set(listbox,'string',message,'value',[]);                       %Update the message in the listbox.
        end
        pause(0.5);                                                         %Pause for 500 milliseconds.
    end
end
if serialcon.BytesAvailable > 0                                             %if there's a reply on the serial line.
    temp = fscanf(serialcon,'%c',serialcon.BytesAvailable);                 %Read the reply into a temporary matrix.
end
tic;                                                                        %Start a timer.
while toc < 10;                                                             %Loop for 10 seconds or until a reply is noted.
    fwrite(serialcon,'A','uchar');                                          %Send the check status code to the Arduino board.
    if serialcon.BytesAvailable > 0                                         %If there's bytes available on the serial line...
        message = [message 'Connected!'];                                   %Add to the message to show that the connection was successful.
        if ishandle(t) && isempty(listbox)                                  %If the user hasn't closed the figure and hasn't specified a listbox...
            set(t,'string',message);                                        %Update the message in the text label on the figure.
        elseif ~isempty(listbox)                                            %Or, if the user did specify a listbox...
            set(listbox,'string',message,'value',[]);                       %Update the message in the listbox.
        end
        break                                                               %Break out of the waiting loop.
    else                                                                    %Otherwise...
        message(end+1) = '.';                                               %Add a period to the end of the message.
        if ishandle(t) && isempty(listbox)                                  %If the user hasn't closed the figure and hasn't specified a listbox...
            set(t,'string',message);                                        %Update the message in the text label on the figure.
        elseif ~isempty(listbox)                                            %Or, if the user did specify a listbox...
            set(listbox,'string',message,'value',[]);                       %Update the message in the listbox.
        end
        pause(0.5);                                                         %Pause for 500 milliseconds.
    end
end
while serialcon.BytesAvailable > 0                                          %Loop through the replies on the serial line.
    pause(0.01);                                                            %Pause for 50 milliseconds.
    temp = fscanf(serialcon,'%d');                                          %Read each reply, replacing the last.
end
if isempty(temp) || temp ~= 222                                             %If no status reply was received...
    delete(serialcon);                                                      %...delete the serial object and show an error.
    fprintf(1,'COULD NOT CONNECT!\n');                                      %End the connection message with an error.
    error(['ERROR IN ARDYOLFACTOMETER: Could not connect to the Arduino board.' ...
        '  Check to make sure the Arduino is connected to the specified serial'...
        ' port and that it is running the ArdyOlfactometer.pde sketch.']);  %...and show an error.
else                                                                        %Otherwise...
    disp('Arduino is connected and ArdyOlfactometer.pde is detected as running.'); %Show that the connection was successful.
end       

%Basic status functions.
ardy.check_serial = @()check_serial(serialcon);                             %Set the function for checking the serial connection.
ardy.check_sketch = @()check_sketch(serialcon);                             %Set the function for checking that the ArdyOlfactometer sketch is running.
ardy.check_version = @()simple_return(serialcon,'B',[]);                    %Set the function for checking which version of the ArdyOlfactometer sketch is loaded.
ardy.booth = @()simple_return(serialcon,'CA',[]);                           %Set the function for returning the booth number saved on the Arduino.
ardy.set_booth = @(int)long_command(serialcon,'Dnn',int);                   %Set the function for setting the booth number saved on the Arduino.
ardy.clear = @()clear_stream(serialcon);                                    %Set the function for clearing the serial line.
ardy.serialcon = serialcon;                                                 %Save the handle for the serial connection for debugging purposes.

%Olfactometer functions.
ardy.queue = @()simple_return(serialcon,'K',[]);                            %Set the function for reading back the currently queued odors on the Arduino.
ardy.odor_delay = @()simple_return(serialcon,'G',[]);                       %Set the function for reading the current trigger-to-odor delay setting on the Arduino.
ardy.odor_dur = @()simple_return(serialcon,'E',[]);                         %Set the function for reading the current odor duration setting on the Arduino.
ardy.odor_isi = @()simple_return(serialcon,'I',[]);                         %Set the function for reading the current onset-to-onset inter-odor interval setting on the Arduino.
ardy.set_queue = @(odors)set_odors(serialcon,odors);                        %Set the function for setting the odor queue on the Arduino.
ardy.set_odor_delay = @(int)long_command(serialcon,'Hnn',int);              %Set the function for setting the current trigger-to-odor delay setting on the Arduino.
ardy.set_odor_dur = @(int)long_command(serialcon,'Fnn',int);                %Set the function for setting the current odor duration setting on the Arduino.
ardy.set_odor_isi = @(int)long_command(serialcon,'Jnn',int);                %Set the function for setting the current onset-to-onset inter-odor interval setting on the Arduino.
ardy.enable = @(i)simple_command(serialcon,'Mi',i);                         %Set the function for enabling or disabling odor presentation.
ardy.check_enable = @()simple_return(serialcon,'N',[]);                     %Set the function for checking the enable/disable status on the Arduino.
ardy.set_odor_string = @(odors)set_odor_string(serialcon,odors);            %Set the function for saving the odor names for each valve in the EEPROM.
ardy.odor_string = @()get_odor_string(serialcon);                           %Set the function for returning the odor names for each valve saved in the EEPROM.
ardy.set_trigger_mode = @(i)simple_command(serialcon,'Oi',i);               %Set the function for setting the trigger mode to software- or hardware-triggered.
ardy.trigger_mode = @()simple_return(serialcon,'P',[]);                     %Set the function for checking the current trigger mode on the Arduino.

%Behavioral control functions.
ardy.digital_ir = @(i)simple_return(serialcon,'1i',i);                      %Set the function for checking the digital state of the behavioral IR inputs on the Arduino.
ardy.analog_ir = @(i)simple_return(serialcon,'2i',i);                       %Set the function for checking the analog reading on the behavioral IR inputs on the Arduino.
ardy.feed = @(i)simple_command(serialcon,'3i',i);                           %Set the function for triggering food/water delivery.
ardy.feed_dur = @()simple_return(serialcon,'4',[]);                         %Set the function for checking the current feeding/water trigger duration on the Arduino.
ardy.set_feed_dur = @(int)long_command(serialcon,'5nn',int);                %Set the function for setting the feeding/water trigger duration on the Arduino.
ardy.stim = @()simple_command(serialcon,'6',[]);                            %Set the function for sending a trigger to the stimulation trigger output.
ardy.stim_dur = @()simple_return(serialcon,'7',[]);                         %Set the function for checking the current stimulation trigger duration on the Arduino.
ardy.set_stim_dur = @(int)long_command(serialcon,'8nn',int);                %Set the function for setting the stimulation trigger duration on the Arduino.
ardy.lights = @(i)simple_command(serialcon,'9i',i);                         %Set the function for turn the overhead cage lights on/off.

pause(2);                                                                   %Pause for 2 seconds.
if isempty(listbox) && ishandle(fig1)                                       %If the Arduino connection messagebox is still open...
    close(fig1);                                                            %Close the figure.
end
while serialcon.BytesAvailable > 0                                          %If there's any junk leftover on the serial line...
    fscanf(serialcon,'%d',serialcon.BytesAvailable);                        %Remove all of the replies from the serial line.
end


%% This function checks the status of the serial connection.
function output = check_serial(serialcon)
if isa(serialcon,'serial') && isvalid(serialcon) && ...
        strcmpi(get(serialcon,'status'),'open')                             %Check the serial connection...
    output = 1;                                                             %Return an output of one.
    disp(['Serial port ''' serialcon.Port ''' is connected and open.']);    %Show that everything checks out on the command line.
else                                                                        %If the serial connection isn't valid or open.
    output = 0;                                                             %Return an output of zero.
    warning('ArdyOlfactometer:NonresponsivePort',...
        'The serial port is not responding to status checks!');             %Show a warning.
end


%% This function checks to see if the ArdyOlfactometer.pde sketch is current running on the Arduino.
function output = check_sketch(serialcon)
fwrite(serialcon,'A','uchar');                                              %Send the check status code to the Arduino board.
output = fscanf(serialcon,'%d');                                            %Check the serial line for a reply.
if output == 222                                                            %If the Arduino returned the number 111...
    output = 1;                                                             %...show that the Arduino connection is good.
else                                                                        %Otherwise...
    output = 0;                                                             %...show that the Arduino connection is bad.
end


%% This function sends the specified command to the Arduino, replacing any "i" characters with the specified input number.
function simple_command(serialcon,command,i)
command(command == 'i') = char(i);                                          %Convert the specified input number to a string.
fwrite(serialcon,command,'uchar');                                          %Send the command to the Arduino board.


%% This function sends the specified command to the Arduino, replacing any "i" characters with the specified input number.
function output = simple_return(serialcon,command,i)
command(command == 'i') = char(i);                                          %Convert the specified input number to a string.
fwrite(serialcon,command,'uchar');                                          %Send the command to the Arduino board.
while serialcon.BytesAvailable == 0 && toc < 1                              %Loop for one second or until there's a reply on the serial line.
    pause(0.001);                                                           %Pause for 1 millisecond to keep from overwhelming the processor.
end
% output = [];                                                                %Create an empty matrix to hold the serial line reply.
% pause(0.005);                                                               %Pause for 5 milliseconds.
% while serialcon.BytesAvailable > 0                                          %Loop as long as there's bytes available on the serial line...
%     output(end+1) = fscanf(serialcon,'%d');                                 %Read each byte and save it to the output matrix.
% end
output = fscanf(serialcon,'%d');                                            %Read each byte and save it to the output matrix.



%% This function sends commands with 16-bit integers broken up into 2 characters encoding each byte.
function long_command(serialcon,command,int)     
i = dec2bin(int16(int),16);                                                 %Convert the 16-bit integer to a 16-bit binary string.
byteA = bin2dec(i(1:8));                                                    %Find the character that codes for the first byte.
byteB = bin2dec(i(9:16));                                                   %Find the character that codes for the second byte.
i = findstr(command,'nn');                                                  %Find the spot for the 16-bit integer bytes in the command.
command(i:i+1) = char([byteA, byteB]);                                      %Insert the byte characters into the command.
fwrite(serialcon,command,'uchar');                                          %Send the command to the Arduino board.


%% This function sets the odors in the queue on the Arduino.
function set_odors(serialcon,odors)
if ~isempty(odors)                                                          %If the odor list isn't empty...
    command = ['L' char(length(odors)) char(odors(:)') 'A'];                %Create the load-odor command.
    fwrite(serialcon,command,'uchar');                                      %Send the command to the Arduino board.
end


%% This function saves the odor names for each valve in the EEPROM on the Arduino.
function set_odor_string(serialcon,odors)
temp = [];                                                                  %Create a temporary matrix to hold the odor name string.
for i = 1:length(odors)                                                     %Step through each entry in the odor names cell array.
    temp = [temp, odors{i}, 1];                                             %Add each odor name to make one long string.
end
temp = [temp, 2];                                                           %Set the last character to a value of 2 to mark the end.
for i = 1:50:length(temp)                                                   %Step through the odor names string in blocks of 100 characters.
    b = (i-1)/50 + 1;                                                       %Grab the block number for this chunk of characters.
    j = min(i+49,length(temp));                                             %Find the index for the last character in this block.
    fwrite(serialcon,['Q' b temp(i:j)],'uchar');                            %Send each block of text to the Arduino board.
    pause(0.2);                                                             %Pause for 200 milliseconds to let the Arduino catch up.
end


%% This function gets the odor names for each valve saved in the EEPROM on the Arduino.
function odors = get_odor_string(serialcon)
checker = 0;                                                                %Create a check variable to stop the following while loop.
temp = [];                                                                  %Create an empty matrix to hold the odor names string.
b = 1;                                                                      %Keep track of the current block being read from the EEPROM.
while checker == 0                                                          %Loop until a zero is found at the end of the odor name string.
    fwrite(serialcon,['R' b],'uchar');                                      %Send the command to the Arduino board to read the current block in the EEPROM.
    tic;                                                                    %Start a timer object.
    while serialcon.BytesAvailable == 0 && toc < 1                          %Loop for one second or until there's a reply on the serial line.
        pause(0.001);                                                       %Pause for 1 millisecond to keep from overwhelming the processor.
    end
    if serialcon.BytesAvailable > 0                                         %If there's bytes available on the serial line...
        temp = [temp, fscanf(serialcon,'%c',serialcon.BytesAvailable)];     %Read the block's string and add it to the odor name string.
    else                                                                    %Otherwise, if there's  no bytes available on the serial line...
        checker = 1;                                                        %Assume we're at the end of the odor name string and stop looping.
    end
    if isempty(temp) || any(temp == 2)                                      %If the last character of the odor name string equals zero...
        checker = 1;                                                        %Assume we're at the end of the odor name string and stop looping.
    end
    b = b + 1;                                                              %Advance the block index.
    pause(0.1);                                                             %Pause for 100 milliseconds to let the Arduino catch up.
end
odors = {};                                                                 %Create an empty cell array to hold the odor names.
temp(temp == 2) = [];                                                       %Kick out all characters with a value of 2.                              
if ~isempty(temp)                                                           %If there was any reply from the Arduino.
    a = [0, find(temp == 1)];                                               %Find all of the delimiters in the odor name string.
    for i = 1:length(a)-1                                                   %Step through each delimiter.
        odors{i} = temp(a(i)+1:a(i+1)-1);                                   %Pull each odor name out of the odor name string.
    end
end


%% This function clears any residual data from the serial line.
function clear_stream(serialcon)
tic;                                                                        %Start a timer.
while serialcon.BytesAvailable == 0 && toc < 0.05                           %Loop for 50 milliseconds or until there's a reply on the serial line.
    pause(0.001);                                                           %Pause for 1 millisecond to keep from overwhelming the processor.
end
while serialcon.BytesAvailable > 0                                          %Loop as long as there's bytes available on the serial line...
    fscanf(serialcon,'%d');                                                 %Read each byte and discard it.
end


%% ***********************************************************************
function Replace_Msg(msgbox,new_msg)

%
%REPLACE_MSG.m - Vulintus, Inc. 2013
%
%   REPLACE_MSG displays messages in a listbox on a GUI, replacing messages
%   at the bottom of the list with new lines.
%
%   Replace_Msg(listbox,new_msg) replaces the last N entry or entries in
%   the listbox or text area whose handle is specified by the variable 
%   "msgbox" with the string or cell array of strings specified in the 
%   variable "new_msg".
%
%   UPDATE LOG:
%   2013-01-24 - Drew Sloan - Function first created.
%   2021-11-26 - Drew Sloan - Added functionality to use scrolling text
%                             areas (uitextarea) as messageboxes.
%

switch get(msgbox,'type')                                                   %Switch between the recognized components.
    
    case 'uicontrol'                                                        %If the messagebox is a listbox...
        switch get(msgbox,'style')                                          %Switch between the recognized uicontrol styles.
            
            case 'listbox'                                                  %If the messagebox is a listbox...
                messages = get(msgbox,'string');                            %Grab the current string in the messagebox.
                if isempty(messages)                                        %If there's no messages yet in the messagebox...
                    messages = {};                                          %Create an empty cell array to hold messages.
                elseif ~iscell(messages)                                    %If the string property isn't yet a cell array...
                    messages = {messages};                                  %Convert the messages to a cell array.
                end
                if ~iscell(new_msg)                                         %If the new message isn't a cell array...
                    new_msg = {new_msg};                                    %Convert the new message to a cell array.
                end
                messages(end+1-(1:length(new_msg))) = new_msg;              %Add the new message where the previous last message was.
                set(msgbox,'string',messages);                              %Show that the Arduino connection was successful on the messagebox.
                set(msgbox,'value',length(messages));                       %Set the value of the listbox to the newest messages.
                drawnow;                                                    %Update the GUI.
                a = get(msgbox,'listboxtop');                               %Grab the top-most value of the listbox.
                set(msgbox,'min',0,...
                    'max',2',...
                    'selectionhighlight','off',...
                    'value',[],...
                    'listboxtop',a);                                        %Set the properties on the listbox to make it look like a simple messagebox.
                drawnow;                                                    %Update the GUI.
                
        end
        
    case 'uitextarea'                                                       %If the messagebox is a uitextarea...
        messages = msgbox.Value;                                            %Grab the current strings in the messagebox.
        if ~iscell(messages)                                                %If the string property isn't yet a cell array...
            messages = {messages};                                          %Convert the messages to a cell array.
        end
        checker = 1;                                                        %Create a matrix to check for non-empty cells.
        for i = 1:numel(messages)                                           %Step through each message.
            if ~isempty(messages{i})                                        %If there any non-empty messages...
                checker = 0;                                                %Set checker equal to zero.
            end
        end
        if checker == 1                                                     %If all messages were empty.
            messages = {};                                                  %Set the messages to an empty cell array.
        end
        if ~iscell(new_msg)                                                 %If the new message isn't a cell array...
            new_msg = {new_msg};                                            %Convert the new message to a cell array.
        end
        messages(end+1-(1:length(new_msg))) = new_msg;                      %Add the new message where the previous last message was.
        msgbox.Value = messages;                                            %Update the strings in the Text Area.
        scroll(msgbox,'bottom');                                            %Scroll to the bottom of the Text Area.
        drawnow;                                                            %Update the GUI.
        
end


