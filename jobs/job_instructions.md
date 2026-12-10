# Implementing a two-task Databricks job

## Learning goal

In this exercise, you will create a Databricks job that runs two notebooks in
sequence:

1. `prepare_reservations` reads, filters, cleans, and deduplicates reservation
   data.
2. `summarize_properties` reads the output from task 1 and creates a
   property-level summary.

You will also learn how to pass a job parameter to task 1 and pass a task value
from task 1 to task 2.

This is a Lakeflow **Job**, not a Lakeflow Spark Declarative Pipeline. Do not
create or run a pipeline for this exercise.

## What will be created

The notebooks use these names:

| Object | Name |
| --- | --- |
| Source table | `trainer_demo.demo_10.raw_reservations` |
| Prepared reservations table | `trainer_demo.demo_10.job_demo_prepared_reservations` |
| Property summary table | `trainer_demo.demo_10.job_demo_property_summary` |

The first notebook creates the `trainer_demo` catalog and `demo_10` schema if
they do not exist, then creates the source table with a 25-row sample if the
table does not already exist. It does not modify an existing source table.
If the table already exists, use that table as the source.

The two output tables are demo-owned tables. The notebooks overwrite both
tables on each successful write. Do not use these names if you need to preserve
existing data.

## Prerequisites

Before you begin, make sure you have:

- Access to a Databricks workspace.
- Access to serverless compute or to a job compute cluster

## 1. Import the notebooks

1. In the Databricks workspace, open **Workspace**.
2. Navigate to or create the folder where you want to store the exercise.
3. Right-click the folder and select **Import**.
4. Import `05_job_prepare_reservations.ipynb`.
5. Repeat the import for `06_job_property_summary.ipynb`.

Keep both notebook names unchanged. The task configuration in this exercise
depends on `05_job_prepare_reservations` and `06_job_property_summary`.

## 2. Create the job

1. Select **Jobs & Pipelines** in the sidebar.
2. Select **Create**, then **Job**.
3. Rename the job to `StayWell - two notebook tasks`.

The job will contain two tasks:

```text
prepare_reservations
        |
        v
summarize_properties
```

## 3. Configure the first task

1. Select **Add task** or use the initial task editor.
2. Set **Task name** to `prepare_reservations`. The spelling must match exactly.
3. Set **Type** to **Notebook**.
4. Set **Source** to **Workspace**.
5. In **Path**, select the imported
   `05_job_prepare_reservations` notebook.
6. Select serverless compute if it is available. Otherwise, select a job
   compute cluster that the Run as identity can use.
7. Select **Save task**.

### Add a job parameter

1. Open the job's **Job details** section.
2. Add a parameter with this key and default value:

   | Key | Default value |
   | --- | --- |
   | `property_id` | `ALL` |

3. Save the job parameter.

The notebook creates a text widget named `property_id`. `ALL` means that the
notebook processes every property. A value such as `PROP-001` restricts the
first task to that property.

The notebook accepts the job parameter automatically because the parameter key
matches the widget name. The widget also allows the notebook to be tested
individually with a default value of `ALL`.

### What task 1 does

The `prepare_reservations` notebook:

1. Reads `property_id`.
2. Creates `trainer_demo.demo_10.raw_reservations` if it is missing.
3. Reads `trainer_demo.demo_10.raw_reservations`.
4. Filters by `property_id`, unless the value is `ALL`.
5. Removes exact duplicates.
6. Keeps only rows that have:
   - a non-null reservation ID;
   - a non-null property ID;
   - non-null check-in and check-out dates;
   - a check-out date on or after the check-in date;
   - a positive `total_amount` no greater than `50000`;
   - a supported status: `confirmed`, `checked_in`, `checked_out`, or
     `cancelled`.
7. Overwrites
   `trainer_demo.demo_10.job_demo_prepared_reservations`.
8. Sets task values for the next task:
   - `output_table` contains the prepared table name.
   - `prepared_count` contains the number of prepared rows.

The task values are set only after the prepared table has been written
successfully.

## 4. Configure the dependent task

1. In the Tasks graph, select **Add task**.
2. Set **Task name** to `summarize_properties`.
3. Set **Type** to **Notebook**.
4. Set **Source** to **Workspace**.
5. In **Path**, select the imported `06_job_property_summary` notebook.
6. In **Depends on**, select `prepare_reservations`.
7. Set **Run if** to **All succeeded**. Task 2 should not run when task 1
   fails.
8. Select compatible compute.

### Add the task parameter

In task 2, open **Parameters** and add:

| Key | Value |
| --- | --- |
| `source_table` | `{{tasks.prepare_reservations.values.output_table}}` |

Enter the value exactly as shown. This dynamic reference reads task 1's
`output_table` task value.

Task 2 verifies that the received table name is
`trainer_demo.demo_10.job_demo_prepared_reservations`. The value returned from
task 1 matches this name in the current notebook.

Do not add a job-level parameter named `source_table`. Task 2 is deliberately
configured to require the task value passed by task 1. Run task 2 as part of
the job rather than by itself.

### What task 2 does

The `summarize_properties` notebook:

1. Reads the `source_table` task parameter.
2. Verifies that it matches
   `trainer_demo.demo_10.job_demo_prepared_reservations`.
3. Reads the prepared Delta table.
4. Groups reservations by `property_id`.
5. Counts all prepared reservations.
6. Counts reservations with `cancelled` status.
7. Calculates cancellation rate as:

   ```text
   cancelled reservations / all prepared reservations * 100
   ```

8. Calculates `non_cancelled_amount` as the sum of `total_amount` for all
   reservations that are not cancelled.
9. Overwrites
   `trainer_demo.demo_10.job_demo_property_summary`.

`non_cancelled_amount` is a data calculation, not recognized accounting
revenue.

## 5. Verify the job configuration

Before running, confirm:

- The job contains `prepare_reservations` and `summarize_properties`.
- The graph shows `prepare_reservations -> summarize_properties`.
- Task 1 uses `05_job_prepare_reservations`.
- Task 2 uses `06_job_property_summary`.
- Task 2 depends on task 1 and has **All succeeded** selected.
- The job parameter is `property_id = ALL`.
- Task 2's `source_table` parameter is
  `{{tasks.prepare_reservations.values.output_table}}`.
- The job's Run as identity has the required table permissions.

Set the job's maximum concurrent runs to `1`. The two notebooks overwrite shared
demo output tables, so concurrent runs or other processes writing to those
tables can produce unexpected snapshots.

## 6. Run the complete job

1. Select **Run now**.
2. Open the run from the job's run history.
3. Confirm that `prepare_reservations` starts first.
4. Open task 1's output.

Task 1 should show:

- the `property_id` value;
- the source and output table names;
- the source row count;
- the prepared row count;
- the task values `output_table` and `prepared_count`.

Task 1 removes the exact duplicate and invalid sample rows. With the default
sample, task 1 processes 25 source rows and keeps 15 valid prepared rows.

When task 1 succeeds, task 2 starts.

Open task 2's output and confirm:

- it received the prepared table name through `source_table`;
- it read the table created by task 1;
- it saved the summary to `job_demo_property_summary`;
- the summary is displayed by `property_id`.

## 7. Inspect the result tables

In Catalog Explorer, refresh `trainer_demo.demo_10` and inspect:

- `job_demo_prepared_reservations`
- `job_demo_property_summary`

You can also run this SQL query:

```sql
SELECT *
FROM trainer_demo.demo_10.job_demo_property_summary
ORDER BY property_id;
```

## 8. Run for one property

Use the arrow next to **Run now** and select **Run now with different
settings**.

Set:

| Parameter | Value |
| --- | --- |
| `property_id` | `PROP-001` |

Run the complete job. Task 1 should now prepare and summarize only the
reservations for `PROP-001`, and task 2 should write a summary containing only
that property.

If `PROP-001` does not exist in the source table, choose one of the property
IDs returned by:

```sql
SELECT DISTINCT property_id
FROM trainer_demo.demo_10.raw_reservations
ORDER BY property_id;
```

Run again with `property_id = ALL` to restore the full snapshot.

## 9. Optional failure exercise

Run the job with a property ID that does not exist.

Task 1 will count zero matching source rows and raise a clear error:

```text
No source reservations found for property_id=...
```

Task 2 will not run because task 1 did not succeed.

The previously successful output tables remain in place after a failed run.
They are not deleted or replaced by task 1's failed run. Use the job run status
and task outputs to determine whether a run succeeded; do not infer success
from the presence of old tables.

## Troubleshooting

### Table not found

Check:

- the catalog and schema names;
- the exact three-part table names;
- whether the Run as identity can access `trainer_demo.demo_10`;
- whether an existing source table has the expected schema.

The notebooks expect `trainer_demo.demo_10.raw_reservations`.

### Permission denied

The Run as identity needs permission to:

- create the `trainer_demo` catalog if it does not exist;
- create the `demo_10` schema if it does not exist;
- use the `trainer_demo` catalog;
- use and create objects in `trainer_demo.demo_10`;
- read `raw_reservations`;
- create and overwrite both `job_demo_` tables.

Choose serverless or job compute that the identity can use.

### Task 2 reports an invalid source table

Check:

- the task name is exactly `prepare_reservations`;
- task 2 depends on task 1;
- task 2's `source_table` parameter is exactly
  `{{tasks.prepare_reservations.values.output_table}}`;
- you run both tasks instead of starting task 2 alone.

Do not put `source_table` in the job-level parameter section.

### Task 1 finds no source rows

The property ID must be `ALL` or an ID that exists in the source table.
Verify available IDs with the SQL query in the one-property run section.

Property IDs are compared with the value converted to uppercase by the
notebook.

### Task 1 finds no valid rows

This can happen if every matching source row fails the cleaning rules. Check
the source for valid IDs, dates, amounts, and supported statuses.

### UI labels differ

Databricks workspaces may show slightly different task or compute labels.
Search for the equivalent setting described above.

## Important behavior notes

- The source sample uses historical dates, so no current-date filter is applied.
- Each output table is overwritten separately. The prepared table and summary
  table are not updated by one atomic transaction.
- If task 2 fails after task 1 succeeds, the new prepared table can exist while
  the summary is still from an earlier run.
- The `dropDuplicates()` operation removes exact duplicate rows across the
  current DataFrame.
- Setting `prepared_count` as a task value is allowed, even though the exercise
  only passes `output_table` to task 2.
- For Databricks documentation, refer to
  [Configure jobs](https://learn.microsoft.com/azure/databricks/jobs/configure-job),
  [Notebook tasks](https://learn.microsoft.com/azure/databricks/jobs/tasks/notebook),
  and [Task values](https://learn.microsoft.com/azure/databricks/jobs/task-values).
