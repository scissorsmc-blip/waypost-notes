# Waypost Notes: Beginner's Start-to-Finish Guide

Welcome. Waypost Notes is a calm, local-first personal workspace built on **Obsidian**, **Granola** meeting notes, and persistent AI memory. You do **not** need a technical background. Take it one step at a time and take breaks whenever you need them.

> **Volunteer-Run Project:** Waypost Notes is built and maintained solely by volunteers in their spare time.

---

## Important Disclaimer & Privacy Warning (Please Read First)

* **Free & Provided "As-Is":** Waypost Notes is shared **free of charge** under the MIT License for personal and educational use. It is provided **"as is," with no warranties, guarantees, or promises of uptime, accuracy, or fitness for any specific purpose**. The creators are not responsible for data loss, sync issues, or decisions made using this system. Waypost Notes is an independent community project and is **not** officially affiliated with Obsidian, Google, Granola, Microsoft, Apple, or any government agency.
* **Not Medical, Legal, or Financial Advice:** AI assistants can make mistakes or invent details. Never rely solely on AI output for medical, VA/disability benefit, legal, tax, or financial decisions. Always confirm important information with a qualified human professional.
* **Public Cloud AI Privacy Warning:** While your notes live as plain files on your own computer, **anything you type into a cloud AI chat or ask the AI to read is sent to that cloud AI service** (unless you run a 100% local offline model like Ollama in Copilot Edition).
  * Keep the following **OUT** of public cloud AI chats and AI-scanned notes: Social Security numbers, bank or credit card numbers, passwords or PINs, sensitive medical or VA claim records, private legal case files, and confidential employer or client data.

---

## Step 1: Pick Your Edition Guide

Both editions give you the exact same calm dark theme, PARA folders, free Granola meeting sync, and 24 modular skills. Pick the guide that matches how you want to work:

### 1. Copilot Edition *(Recommended for Beginners & Mobile)*
* Everything runs inside **one single app: Obsidian** using the [Obsidian Copilot plugin](https://github.com/logancyang/obsidian-copilot).
* Pre-configured for free Google Gemini, and works with **any Copilot-compatible AI** (OpenAI, Claude, Groq, OpenRouter, or local offline Ollama).
* **Open the full step-by-step checklist:** **[Copilot Edition Beginner Guide](editions/copilot/BEGINNER_GUIDE.md)**

### 2. Antigravity Edition *(Desktop Power Workspace)*
* Pairs **Obsidian** (zero plugins required) with the official **Google Antigravity** desktop app and CLI.
* Uses simple Google account sign-in with no API key setup.
* **Open the full step-by-step checklist:** **[Antigravity Edition Beginner Guide](editions/antigravity/BEGINNER_GUIDE.md)**

---

## Quick One-Command Installers

If you already know which edition you want, copy one command below (or run the interactive installer to choose on screen):

* **Copilot Edition (Windows PowerShell):**
  ```powershell
  irm https://raw.githubusercontent.com/scissorsmc-blip/waypost-notes/main/installers/install-copilot-windows.ps1 | iex
  ```
* **Copilot Edition (macOS Terminal):**
  ```bash
  curl -fsSL https://raw.githubusercontent.com/scissorsmc-blip/waypost-notes/main/installers/install-copilot-mac.sh | bash
  ```
* **Antigravity Edition (Windows PowerShell):**
  ```powershell
  irm https://raw.githubusercontent.com/scissorsmc-blip/waypost-notes/main/installers/install-antigravity-windows.ps1 | iex
  ```
* **Antigravity Edition (macOS Terminal):**
  ```bash
  curl -fsSL https://raw.githubusercontent.com/scissorsmc-blip/waypost-notes/main/installers/install-antigravity-mac.sh | bash
  ```

---

## Need to Uninstall Later?

You can cleanly remove Waypost Notes at any time. The guided uninstaller keeps your notes safe unless you explicitly type `DELETE`, and lets you pick which desktop apps (Obsidian, Granola, Antigravity, Syncthing) to remove while leaving OneDrive, Google Drive, and iCloud untouched.

* **Windows (PowerShell):**
  ```powershell
  irm https://raw.githubusercontent.com/scissorsmc-blip/waypost-notes/main/installers/uninstall-windows.ps1 | iex
  ```
* **macOS (Terminal):**
  ```bash
  curl -fsSL https://raw.githubusercontent.com/scissorsmc-blip/waypost-notes/main/installers/uninstall-mac.sh | bash
  ```

For full screenshots, skill details, and the community Ideas Board, visit **[waypostnotes.com](https://waypostnotes.com)**.
