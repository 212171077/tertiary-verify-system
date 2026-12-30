# Institution task history migration (existing deployments)

New Docker/MySQL test databases and other clean schemas are generated from the
updated JPA mapping. Existing databases may still have the old unique index on
`task.class_id`; Hibernate's schema update is not guaranteed to remove it.
`class_id` identifies the institution, not the task itself. The primary key
`task.id` remains unique, and task IDs are never reused.

Before deploying the new build, back up the production database and have the
database administrator inspect its indexes in the correct schema:

```sql
SELECT INDEX_NAME,
       NON_UNIQUE,
       GROUP_CONCAT(COLUMN_NAME ORDER BY SEQ_IN_INDEX) AS indexed_columns
FROM INFORMATION_SCHEMA.STATISTICS
WHERE TABLE_SCHEMA = DATABASE()
  AND TABLE_NAME = 'task'
GROUP BY INDEX_NAME, NON_UNIQUE;
```

If there is a unique non-primary index whose sole column is `class_id`,
replace that exact index with a non-unique index. For example, substituting the
actual verified index name and omitting `ADD INDEX` if Hibernate has already
created `task_class_idx`:

```sql
ALTER TABLE task
  DROP INDEX `<confirmed-old-class_id-only-unique-index>`,
  ADD INDEX task_class_idx (class_id, class_name);
```

This does not delete or rewrite task rows; completed registration and priority
requests remain available in the database. Do not drop the primary key, unrelated
indexes, or foreign keys. If the old unique index does not exist, no migration
is needed other than ensuring a non-unique index covers `class_id, class_name`.

Apply this through the deployment's ordinary reviewed database change process,
before accepting repeated prioritisation requests for an institution. The local
E2E runner never opens or alters an existing production schema.
