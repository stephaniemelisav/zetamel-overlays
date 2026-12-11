@echo off
title Zetamel overlays - servidor local
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0serve-overlays.ps1"
