# Jobs

Everything HTMseek does with documents is done in the background, by jobs: reading a source, storing a document, each step of the models. The page **Jobs** shows how they get on. It is for who is signed in.

![The Jobs page during a first reading: six numbers at the top, the documents through the steps as bars, and the jobs run by hour](../images/jobs.webp)

How far the documents are, and what failed, is of **one collection**: the one you are in. The queue, what was run, the tasks and the processes are of **all collections**, as these share them.

## What is there

| Panel | What it says |
|---|---|
| The six numbers | what finished in the time you chose, what failed, what waits, what runs, what is done later, and how long the oldest job has waited |
| Documents through the steps | for each step how many documents are done, wait and failed. Below it: how many pieces wait for the models, and how long that will take once it can be told |
| Jobs run | by hour, or by day with **Last 7 days**. A job that is tried again counts each time |
| Time a step takes | the median for one piece or document |
| Failures by error | what failed, until somebody has it done again |
| On a schedule | what is done regularly, when it was last and when it will be next |
| Processes | who does the work, and when each was last heard from |

Click a number, a step, a bar or an error to list the jobs behind it. The address holds what you clicked, so you can copy it.

**Time a step takes** is the panel to read when you want to know how long a reading will take. [What takes long](time.md) shows how.

## Do something again

A step that fails because a model did not answer is tried again by itself. What still fails after that stays under *Failures by error*, with the step and the reason, and with buttons to run it again.

In the walk for this manual nothing failed, so these buttons were not pressed.

## Hold the work of the models

An administrator can have all work of the models wait, for instance to have the computer for something else. Press **Hold the work of the models**, and confirm.

While it is held:

- sources are still read;
- nothing is stored or worked on, and the crew answers no question;
- the Jobs page says who holds it, for all collections.

**Let it go on** ends the hold.

## Job lists

**Job lists** shows the queue itself, job by job, in four lists: *Waiting*, *Running*, *Later* and *Failed*.

## Times on this page

Point at "3 minutes ago" to see the exact time. Some of these exact times are in UTC and others in your own time zone, on the same page. This is a known fault ([issue #125](https://github.com/MadBomber/htmseek/issues/125)).
