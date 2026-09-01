import sys
import os
import generalUtilities
from applicationConfiguration import IsRunningIronPython

from generalUtilities import SUBMIT_OUTPUT_VARIABLE_NAME
from generalUtilities import STATUS_OUTPUT_VARIABLE_NAME
from generalUtilities import QUEUES_OUTPUT_VARIABLE_NAME
from generalUtilities import PE_OUTPUT_VARIABLE_NAME
from generalUtilities import GENERIC_OUTPUT_VARIABLE_NAME
from generalUtilities import JOBID_INPUT_VARIABLE_NAME
from generalUtilities import QUEUES_INPUT_VARIABLE_NAME
from generalUtilities import PE_INPUT_VARIABLE_NAME

def main(args, environment, enablePrints = False):
    if len(args) == 0:
        raise generalUtilities.NonZeroExitCodeException(1, "Expected a script argument as the type of method to parse: I.E. '-submit' or '-status'")
    
    if len(args) > 2:
        raise generalUtilities.NonZeroExitCodeException(1, "Too many arguments passed to script.  Expected 1 or 2, but was " + len(args))
    
    commandToParse = args[0].upper()
    
    if(len(args) == 2):
        parseMarker = args[1]
    else:
        parseMarker = ""
    
    if(commandToParse == "-SUBMIT"):
        _parseSubmitCommand(environment, parseMarker, generalUtilities.defineRsmVariable, enablePrints)
    elif(commandToParse == "-STATUS"):
        _parseStatusCommand(environment, parseMarker, generalUtilities.defineRsmVariable, enablePrints)
    elif(commandToParse == "-QUEUES"):
        _parseQueuesCommand(environment, parseMarker, generalUtilities.defineRsmVariable, enablePrints)
    elif commandToParse == "-GENERIC":
        generalUtilities.ParseGenericCommand(environment, parseMarker, generalUtilities.defineRsmVariable, enablePrints)
    elif commandToParse == "-ALLSTATUS":
        _parseAllStatusCommand(environment, parseMarker, generalUtilities.defineRsmVariable, enablePrints)
    elif commandToParse == "-ALLQUEUES":
        _parseAllQueuesCommand(environment, parseMarker, generalUtilities.defineRsmVariable, enablePrints)
    elif commandToParse == "-LOAD":
        _parseLoadCommand(environment, parseMarker, generalUtilities.defineRsmVariable, enablePrints)
    else:
        raise generalUtilities.NonZeroExitCodeException(1, "'" + args[0] + "' could not be parsed as a valid method to parse.")
    
    return 0

def _parseSubmitCommand(environment, parseMarkerString, defineRsmVariableFunc, enablePrints):
    # Get the Standard Output
    stdOut = generalUtilities.GetStdOutVariable(environment, disallowBlankStdOut=True)
    
    # Check to see if the output has the parse marker, if it does, then split the string and set the stdout equal to the half after the Marker String
    stdOut = generalUtilities.ReduceStdOutBasedOnParseMarker(stdOut, parseMarkerString)
    
    # StdoutList is comprised of the lines of stdout from after the parse Marker
    stdOutList = generalUtilities.CreateListByNewlineAndRemoveBlankLines(stdOut)
    
    # TODO: Can/should this parsing be increased to "Your job" for more accurate parsing?
    for line in stdOutList:
        if(line.startswith("Submit job")):
            # This is the Submit Parsing for the line "Your job ### (Script_Name) has been submitted"
            # Donau 返回值格式 Submit job <11> successfully.
            result = line.split('<')[1].split('>')[0]
            if result:
                defineRsmVariableFunc(SUBMIT_OUTPUT_VARIABLE_NAME, result)
                return
    
    generalUtilities.FailedToParseStdOut("Submit", stdOut, 5, enablePrints)
    
    return

def _parseStatusCommand(environment, parseMarkerString, defineRsmVariableFunc, enablePrints):
    # We need the jobid to find the correct job in the list, it should always be output, if its not then Error.
    jobId = environment.get(JOBID_INPUT_VARIABLE_NAME)
    if(generalUtilities.IsNoneOrWhitespace(jobId)):
        raise generalUtilities.NonZeroExitCodeException(2, "NonExistant JOBID Variable From Primary Command: '" + JOBID_INPUT_VARIABLE_NAME + "'")
    
    # Get the Standard Output and Error
    stdOut = generalUtilities.GetStdOutVariable(environment, disallowBlankStdOut=False)
    stdErr = generalUtilities.GetStdErrVariable(environment)
    
    # Check to see if the output has the parse marker, if it does, then split the string and set the stdout equal to the half after the Marker String
    stdOut = generalUtilities.ReduceStdOutBasedOnParseMarker(stdOut, parseMarkerString)
    
    # StdoutList is comprised of the lines of stdout from after the parse Marker
    stdOutList = generalUtilities.CreateListByNewlineAndRemoveBlankLines(stdOut)
    stdErrList = generalUtilities.CreateListByNewlineAndRemoveBlankLines(stdErr)
    
    # Unknown status if any stderr is found...
    if(len(stdErrList) > 0):
        defineRsmVariableFunc(STATUS_OUTPUT_VARIABLE_NAME, 'UNKNOWN')
        return

    # Command with no output at all means there was some problem
    if(len(stdOutList) == 0):
        defineRsmVariableFunc(STATUS_OUTPUT_VARIABLE_NAME, 'UNKNOWN')
        generalUtilities.RaiseNoOutputFromStdOutError()
    
    # If the output is less than 2 lines, then there is some problem.  Should be a header and an active job line at least...
    if(len(stdOutList) < 2):
        defineRsmVariableFunc(STATUS_OUTPUT_VARIABLE_NAME, 'UNKNOWN')
        generalUtilities.FailedToParseStdOut("Status", stdOut, 5, enablePrints)

    statusLine = stdOutList[1]
    lineSplit = statusLine.strip().split();
    if(len(lineSplit) > 3):
        status = lineSplit[2].strip()
    else:
        # This means we have found the line we want, but the format isn't correct...
        defineRsmVariableFunc(STATUS_OUTPUT_VARIABLE_NAME, 'UNKNOWN')
        generalUtilities.FailedToParseStdOut("Status", stdOut, 5, enablePrints)

    defineRsmVariableFunc(STATUS_OUTPUT_VARIABLE_NAME, _parseStatus(status))
    return

def _parseStatus(status):
    if('FAILED' == status):
        return 'FAILED'
    elif('SUCCEEDED' == status):
        return 'FINISHED'
    elif('RUNNING' == status):
        return 'RUNNING'
    elif('WAITING' == status or 'PENDING' in status or 'STOPPED' in status or 'SSTOPPED' in status):
        return 'QUEUED'
    else:
        return 'UNKNOWN'

    
def ValidateOutputFromQueuesCommand(environment, parseMarkerString, defineRsmVariableFunc, enablePrints):
    stdErr = generalUtilities.GetStdErrVariable(environment)
    if(not generalUtilities.IsNoneOrWhitespace(stdErr)):
        # if StdErr has some valid content then the command has failed.  We will just ignore the command and go on sucessfully
        defineRsmVariableFunc(QUEUES_OUTPUT_VARIABLE_NAME, 'TRUE')
        return None
    
    # Get the Standard Output
    stdOut = generalUtilities.GetStdOutVariable(environment)
    
    # Check to see if the output has the parse marker, if it does, then split the string and set the stdout equal to the half after the Marker String
    stdOut = generalUtilities.ReduceStdOutBasedOnParseMarker(stdOut, parseMarkerString)
    
    # StdoutList is comprised of the lines of stdout from after the parse Marker
    stdOutList = generalUtilities.CreateListByNewlineAndRemoveBlankLines(stdOut)
    
    # If the output is less than 2 lines, then there is some problem.
    if(len(stdOutList) < 2):
        generalUtilities.FailedToParseStdOut("Queues", stdOut, 0, enablePrints)
        defineRsmVariableFunc(QUEUES_OUTPUT_VARIABLE_NAME, 'TRUE')
        return None
    
    return stdOutList

def _parseAllQueuesCommand(environment, parseMarkerString, defineRsmVariableFunc, enablePrints):
    stdOutList = ValidateOutputFromQueuesCommand(environment, parseMarkerString, defineRsmVariableFunc, enablePrints)
    if stdOutList == None:
        return
    
    queueList = []
    # Dont look at the first line, its a header...
    for line in stdOutList[1:]:
        # We need to strip any leading spaces and then split by spaces and get the first item, it will be the queue name *only*
        queueList.append(line.lstrip().split()[0])
    
    defineRsmVariableFunc(GENERIC_OUTPUT_VARIABLE_NAME, str(queueList))
    return

def _parseQueuesCommand(environment, parseMarkerString, defineRsmVariableFunc, enablePrints):
    stdErr = generalUtilities.GetStdErrVariable(environment)
    if(not generalUtilities.IsNoneOrWhitespace(stdErr)):
        defineRsmVariableFunc(QUEUES_OUTPUT_VARIABLE_NAME, 'FALSE')
        return

    # Get the Standard Output
    stdOut = generalUtilities.GetStdOutVariable(environment, disallowBlankStdOut=True)
    
    # Check to see if the output has the parse marker, if it does, then split the string and set the stdout equal to the half after the Marker String
    stdOut = generalUtilities.ReduceStdOutBasedOnParseMarker(stdOut, parseMarkerString)
    
    # StdoutList is comprised of the lines of stdout from after the parse Marker
    stdOutList = generalUtilities.CreateListByNewlineAndRemoveBlankLines(stdOut)
    
    if(len(stdOutList) < 2):
        # if StdOut has no valid content.  We will just ignore the command and go on sucessfully
        defineRsmVariableFunc(QUEUES_OUTPUT_VARIABLE_NAME, 'FALSE')
        return

    queueName = environment.get(QUEUES_INPUT_VARIABLE_NAME)

    queueNameByCmd = stdOutList[1].strip().split()[0]
    if(queueName == queueNameByCmd):
        defineRsmVariableFunc(QUEUES_OUTPUT_VARIABLE_NAME, 'TRUE')
    else:
        defineRsmVariableFunc(QUEUES_OUTPUT_VARIABLE_NAME, 'TRUE')
    return

def _parseAllStatusCommand(environment, parseMarkerString, defineRsmVariableFunc, enablePrints):
    stdOut = generalUtilities.GetStdOutVariable(environment, True)
    
    # Check to see if the output has the parse marker, if it does, then split the string and set the stdout equal to the half after the Marker String
    stdOut = generalUtilities.ReduceStdOutBasedOnParseMarker(stdOut, parseMarkerString)
    
    # StdoutList is comprised of the lines of stdout from after the parse Marker
    stdOutList = generalUtilities.CreateListByNewlineAndRemoveBlankLines(stdOut)

    if len(stdOutList) < 2:
        generalUtilities.FailedToParseStdOut("getAllStatus", stdOut, 5, enablePrints)
    
    statusDict = {}
    status = ""
    cores = "-1"
    queue = ""
    username = ""
    jobname = ""
    for line in stdOutList[1:]:
        if 'no matches' in line:
            statusDict['-1'] = ['UNKNOWN']
            break
        statusList = line.split()
        status = _parseStatus(statusList[2].strip())
        queue = statusList[5].strip()
        username = statusList[3].strip()
        jobname = statusList[1].strip()
        statusDict[line.split()[0].strip()] = [status, cores, queue, username, jobname]
        
    defineRsmVariableFunc(GENERIC_OUTPUT_VARIABLE_NAME, str(statusDict))
    return

def _parseLoadCommand(environment, parseMarkerString, defineRsmVariableFunc, enablePrints):
    # Get the Standard Output
    stdOut = generalUtilities.GetStdOutVariable(environment, True)
   
    # Check to see if the output has the parse marker, if it does, then split the string and set the stdout equal to the half after the Marker String
    stdOut = generalUtilities.ReduceStdOutBasedOnParseMarker(stdOut, parseMarkerString)
    
    # StdoutList is comprised of the lines of stdout from after the parse Marker
    stdOutList = generalUtilities.CreateListByNewlineAndRemoveBlankLines(stdOut)
    
    if len(stdOutList) < 2:
        generalUtilities.FailedToParseStdOut("getLoad", stdOut, 5, enablePrints)
    
    loadDict = {}
    for line in stdOutList[1:]:
        splitLine = line.split()
        if len(splitLine) == 2:
            machineName = splitLine[0]
            coreCounts = splitLine[1].split('/')
            if len(coreCounts) != 4:
                print("Invalid load line found: " + str(line))
                busyPercent = 0
                totalCores = 0
            else:
                busyCores = int(coreCounts[0])
                totalCores = int(coreCounts[3]) - int(coreCounts[2])
                busyPercent = 0 if totalCores == 0 else int(busyCores * 100 / totalCores)
            
            loadDict[machineName] = [ busyPercent, totalCores ]
        else:
            print("Invalid load line found: " + str(line))
            
    defineRsmVariableFunc(GENERIC_OUTPUT_VARIABLE_NAME, str(loadDict))
    return

try:
    if IsRunningIronPython:
        exitCode = main(ipyArgv, ipyEnviron)
        sys.exit(exitCode)
    else:
        if __name__ == '__main__':
            exitCode = main(sys.argv[1:], os.environ)
            sys.exit(exitCode)
except generalUtilities.NonZeroExitCodeException as e:
    generalUtilities.customPrint("RSM_HPC_ERROR=" + e.message, True)
    sys.exit(e.exitCode)

