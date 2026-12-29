# Jobs

Everything HTMseek does with documents is done in the background, by jobs. The page **Jobs** shows how they get on. It is for who has signed in.

How far the documents are, and what failed, is of **one collection**, which you choose at the top. The queue, what was run, the tasks and the processes are of **all collections**, as these share them.

## What is there

| Panel | What it says |
|---|---|
| The six numbers | What finished in the time you chose, what failed, and what waits, runs or is done later. "Later" is mostly a second try of something that did not work |
| Documents through the steps | For each step how many documents are done, wait and failed |
| Jobs run | By hour or by day. A job that is tried again counts each time |
| Time a step takes | The median for one memory or document, without the time it waited |
| Failures by error | What failed for good, until somebody has it done again |
| On a schedule | What is done regularly, when it was last and will be next |
| Processes | Who does the work. One that was not heard from for five minutes is gone |
| Workers that hang | Only when there are any: sources whose reading was given up while its worker still waits for them. [Start the jobs again](troubleshooting.md#on-the-jobs-page) |

Click a step, a bar or an error to list the jobs behind it. All of that is in the address, so you can copy it.

HTMseek writes down what was run for eight days; the setting `runs_kept_days` changes that. `job_rows_shown` says how many jobs are listed at once.

## Do something again

A step that fails because a model did not answer is tried again by itself. What still fails after that, or cannot succeed, stays under *Failures by error*. **Run again** does one of them, **Run all that failed again** all with that step or error.

A failure "The job was lost" means that the job was started several times and never came to its end. Perhaps the jobs were stopped each time; perhaps this document is what stops them.

## Hold the work of the models

An administrator can have all of it wait, for instance to have the computer for something else. What is at work is finished first. Sources are still read, but nothing is stored or worked on until an administrator lets it go on, also after a restart. The crew takes no question meanwhile, and the caretakers' robots look at no case. A search by meaning still asks the small model that makes embeddings. The pages say who holds it.

## Job lists

**Job lists** shows the queue itself, job by job. Under *Failed* are only jobs that are no step of a document, such as the reading of a source. Everybody who has signed in can run one again; an administrator can discard it.
