@echo off
if not defined BUILDKITE_COMMAND_EXIT_STATUS exit /b 0
if "%BUILDKITE_COMMAND_EXIT_STATUS%"=="0" exit /b 0
buildkite-agent annotate --scope job --style error --context command-exit "Command exited with status %BUILDKITE_COMMAND_EXIT_STATUS%."
if errorlevel 1 echo Could not annotate command failure 1>&2
exit /b 0
