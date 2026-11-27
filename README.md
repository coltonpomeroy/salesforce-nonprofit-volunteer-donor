# Nonprofit Volunteer and Donor Hub for Salesforce

Fill volunteer shifts without overbooking, keep a fair waitlist, roll up every volunteer hour, track recurring gifts, thank donors on time, and spot the ones who are slipping away. Standalone: no NPSP or managed package required, so it installs in any Developer Edition, sandbox, or scratch org.

Built by Sooner Tech Solutions, https://soonertechsolutions.com

![CI](https://github.com/coltonpomeroy/salesforce-nonprofit-volunteer-donor/actions/workflows/ci.yml/badge.svg)

> All programs, supporters, shifts, gifts, and numbers in this repo, its scripts, and its screenshots are **fictional sample data** created for the demo.

![Nonprofit Hub dashboard showing fictional sample data](docs/screenshots/nonprofit-dashboard.png)

*The Nonprofit Hub dashboard in a Developer Edition org: 12 months of fictional sample volunteer hours, giving, upcoming shifts, and top volunteers.*

![Lower half of the Nonprofit Hub dashboard, fictional sample data](docs/screenshots/nonprofit-dashboard-2.png)

*The rest of the same dashboard: upcoming shifts filled vs open, top volunteers by hours, and lapsed donors to call. Fictional sample data only.*

![Contact record with volunteer and donor rollups, fictional sample data](docs/screenshots/nonprofit-contact.png)

*Harper Sample 08, a fictional sample supporter, with the Volunteer and Donor Summary: 9 volunteer hours, 4 shifts attended, Active donor status, $505 lifetime giving, and 14 gifts.*

## What it does

| Feature | How it works |
| --- | --- |
| **Programs, shifts, signups** | `Program__c` groups work and giving. `Volunteer_Shift__c` has a start, end, location, and capacity. `Volunteer_Signup__c` links a Contact to a shift with a status: Confirmed, Waitlisted, Attended, No Show, or Cancelled. |
| **Capacity and waitlist** | New signups take a slot while one is open, then join the waitlist with a numbered position. Shifts are locked with `FOR UPDATE`, so two people cannot grab the last slot at the same time. |
| **Automatic promotion** | When someone cancels, a signup is deleted, or capacity goes up, the first person on the waitlist is promoted and flagged `Promoted From Waitlist`. |
| **Hours rollups** | Marking a signup Attended defaults its hours to the shift length. Each Contact gets `Volunteer Hours` and `Shifts Attended`. |
| **Gifts and recurring gifts** | `Gift__c` records donations. `Recurring_Gift__c` (monthly, quarterly, annually) creates installments nightly, catches up missed ones, and ends itself after the end date. |
| **Donor lifetime and status** | Each Contact gets lifetime giving, giving in the last 365 days, gift count, first and last gift dates, and a status: **New** (first gift inside the window), **Active** (gave before and inside it), or **Lapsed** (nothing inside it). The window is configurable and defaults to 365 days. A nightly batch keeps status current as time passes. |
| **Thank you tasks** | Each recent gift creates a thank you task for the gift owner, due in 2 days. Major gifts (default $1,000 or more) are high priority. The task points to the included **Gift Thank You** email template, so a person always sends the note. Nothing is emailed automatically. Old gifts loaded in bulk (older than 30 days by default) do not create tasks. |
| **Dashboard** | A Lightning Web Component on the **Nonprofit Hub** app page shows volunteer hours, active volunteers, next 30 days fill rate, giving by month (one time vs recurring), donor retention, upcoming shifts filled vs open with waitlists, top volunteers, and lapsed donors to call. |
| **Contact page** | A "Volunteer and Donor Summary" section and related lists for signups, gifts, and recurring gifts on the Contact layout. |

## Architecture

```mermaid
flowchart LR
    subgraph Volunteering
        P[(Program__c)] --> SH[(Volunteer_Shift__c)]
        SH --> SU[(Volunteer_Signup__c)]
    end
    subgraph Giving
        RG[(Recurring_Gift__c)] -- nightly installments --> G[(Gift__c)]
    end
    C[(Contact)]
    SU -- trigger --> SS[ShiftSignupService<br/>capacity, waitlist, promotion]
    SH -- capacity raised --> SS
    SS -- Filled, Waitlisted --> SH
    SS --> VH[VolunteerHoursService] -- hours, shifts --> C
    G -- trigger --> DS[DonorStatsService] -- lifetime, last 365, New/Active/Lapsed --> C
    G -- trigger --> TY[GiftThankYouService] --> T[(Task + Gift Thank You template)]
    CFG[[Nonprofit_Setting__mdt]] --> DS & TY
    JOB((Nightly 2 AM)) --> NJ[NonprofitNightlyJob] --> RGS[RecurringGiftService] --> G
    NJ --> DR[DonorStatusRefreshBatch] --> DS
    C & SH & G --> DC[NonprofitDashboardController] --> LWC[nonprofitDashboard LWC on the Nonprofit Hub app]
```

### What is in the box

```
force-app/main/default
  applications/       Nonprofit Hub Lightning app
  classes/            ShiftSignupService, VolunteerHoursService, DonorStatsService,
                      GiftThankYouService, RecurringGiftService, NonprofitNightlyJob,
                      DonorStatusRefreshBatch, NonprofitDashboardController,
                      NonprofitSettings, plus tests and a test data factory
  customMetadata/     Default settings
  email/              Nonprofit Templates folder with the Gift Thank You template
  flexipages/         Nonprofit Dashboard app page
  layouts/            Contact layout with the summary section and related lists
  lwc/                nonprofitDashboard (with Jest tests)
  objects/            Program, Volunteer Shift, Volunteer Signup, Gift, Recurring Gift,
                      Contact rollup fields, Nonprofit Setting metadata type
  permissionsets/     Nonprofit_Hub_Admin
  triggers/           VolunteerSignupTrigger, VolunteerShiftTrigger, GiftTrigger
scripts/
  deploy.sh                     deploy, test, assign permissions, load sample data, schedule
  apex/load-sample-data.apex    fictional sample programs, supporters, shifts, and gifts
  apex/remove-sample-data.apex
  apex/schedule-nightly.apex
```

## Setup with the sf CLI

Requirements: [Salesforce CLI](https://developer.salesforce.com/tools/salesforcecli) and a Developer Edition, sandbox, or scratch org. NPSP is not needed.

```bash
git clone https://github.com/coltonpomeroy/salesforce-nonprofit-volunteer-donor.git
cd salesforce-nonprofit-volunteer-donor

# 1. Log in (opens a browser)
sf org login web --alias nonprofit-hub --set-default
#    For a My Domain or sandbox add: --instance-url https://yourdomain.my.salesforce.com

# 2. Deploy, run tests, assign the permission set, load sample data, schedule the nightly job
./scripts/deploy.sh nonprofit-hub

# 3. Open the dashboard
sf org open --target-org nonprofit-hub --path lightning/n/Nonprofit_Dashboard
```

Note: the included Contact layout replaces the org's default `Contact Layout`. If your org has customized it, remove `force-app/main/default/layouts` before deploying and add the fields by hand.

### Configure

Setup, Custom Metadata Types, Nonprofit Setting, `Default`:

* `Lapsed After Days` (default 365): no gift in this many days means Lapsed.
* `Thank You Due Days` (default 2): due date for thank you tasks.
* `Thank You Window Days` (default 30): only gifts dated inside this window get a task.
* `Major Gift Amount` (default 1000): gifts at or above this get a high priority task.

### Redeploying after the job is scheduled

Salesforce blocks deploying a class that has scheduled jobs pending. Abort the `Nonprofit Hub nightly` job in Setup, Scheduled Jobs before you redeploy, or turn on Setup, Deployment Settings, "Allow deployments of components when corresponding Apex jobs are pending".

## Tests

* Apex: 17 tests in 5 classes (100% passing, every class in this app at 93% coverage or higher on the demo org) cover capacity and waitlist ordering, cancellation, delete, undelete and capacity increase promotion, bulk signups of 200, hours defaults and rollups, lifetime giving, refunds, New / Active / Lapsed rules, thank you tasks and major gift priority, recurring catch up and end dates, the nightly job and scheduler, and the dashboard math (fill rate, giving by month, retention).
* LWC: Jest tests for the dashboard render, empty states, error state, and formatters.

```bash
npm install
npm run test:unit    # LWC Jest tests
npm run lint:apex    # Apex parse and format check
```

## Screenshots

All screenshots show fictional sample data from the demo org.

- [Dashboard](docs/screenshots/nonprofit-dashboard.png): volunteer hours, active volunteers, fill rate, total giving, donor retention, and giving by month.
- [Dashboard, continued](docs/screenshots/nonprofit-dashboard-2.png): upcoming shifts, top volunteers, and lapsed donors.
- [Contact record](docs/screenshots/nonprofit-contact.png): Harper Sample 08 with volunteer and donor rollup fields.

## More Sooner Tech Salesforce demos

These three apps are standalone SFDX projects. They can run in the same Developer Edition org, and each has its own repo, tests, and clearly labeled fictional sample data.

- [Brokerage Speed to Lead](https://github.com/coltonpomeroy/salesforce-speed-to-lead): Routes inbound real estate leads to the right agent, times first response, and escalates the ones nobody has touched.
- **Nonprofit Volunteer and Donor Hub** (this repo): Shift capacity and waitlists, volunteer hour rollups, gifts and recurring gifts, and donor status. No NPSP required.
- [AI Lead Scoring with Agentforce](https://github.com/coltonpomeroy/salesforce-agentforce-lead-scoring): Explainable rule based scores, AI explanations and first touch drafts, and Agentforce agent actions.

## Want this for your nonprofit?

Sooner Tech Solutions builds Salesforce systems for nonprofits and small teams. Reach out at https://soonertechsolutions.com.

## License

[MIT](LICENSE). Built by Sooner Tech Solutions, https://soonertechsolutions.com
