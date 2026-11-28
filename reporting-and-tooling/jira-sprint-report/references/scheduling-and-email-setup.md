# Setting up the recurring schedule + email delivery

This skill only defines *what* to do when it runs. Making it run
automatically every weekday at 08:00 and email the result is a separate
setup step on Anthropic's **Scheduled tasks** feature (currently in Claude
Cowork). These details are accurate as of Aug 2026 — worth a quick check
of support.claude.com if something below looks out of date by the time
you set this up.

## 1. Set up the scheduled task

1. In Claude Cowork, click **Scheduled** in the left sidebar.
2. Click **New task** → **Set up manually** (or **Create with Claude** and
   describe it in your own words — Claude will ask clarifying questions).
3. Fill in:
   - **Task name**: e.g. "Daily Jira sprint report"
    - **Prompt**: something like — *"Run the jira-sprint-report skill
      against the `<PROJECT_KEY>` project's active sprint, build the
      markdown + Word report, and email both files to the addresses in
      references/email-recipients.md."*
   - **Frequency**: the built-in options are hourly, daily, weekly, or
     weekdays. There isn't a native "Mon–Sat" preset — daily is closest;
     if a custom day-of-week picker isn't available when you set this up,
     the practical options are (a) use daily and manually skip/cancel the
     Sunday run, or (b) create it as a Monday–Friday (weekdays) task and
     add a second weekly task for Saturday only.
   - **Time**: 08:00.
4. Save it. Scheduled tasks run in the cloud even if your computer is
   asleep.

## 2. Connect an email-sending tool

Scheduled tasks only have the connectors you've already set up. To
actually send the two emails, connect **Gmail** (or Outlook, if that's
your provider) as a connector before the task runs, so the task prompt
can instruct Claude to send mail through it. Without a connected email
tool, this skill will still produce the report files but can't send them
— it'll say so rather than pretending the email went out.

## 3. Fill in the recipient addresses

Edit `references/email-recipients.md` in this skill and replace both
placeholders with your real work and personal addresses.

## Notes / limits worth knowing

- Scheduled tasks work with files saved to your Claude account and your
  connectors — they aren't tied to a folder on your computer.
- You can pause, resume, edit, or manually trigger any scheduled task from
  the Scheduled tasks page at any time — worth running it once manually
  after setup to confirm the email actually lands before trusting the
  8am run.
