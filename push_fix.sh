#!/bin/bash
cd /home/orangepi/.picoclaw/workspace/ne555-tester
git add -A
git commit -m "fix: add contents:write permission to CI workflow for git push"
git push origin main
