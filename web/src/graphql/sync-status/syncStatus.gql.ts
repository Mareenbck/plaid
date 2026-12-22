import { gql } from '@apollo/client';

export const SYNC_STATUS_QUERY = gql`
  query SyncStatus {
    syncStatus {
      historyDays
      recurringJobs {
        key
        name
        schedule
        nextRunAt
        late
        lastRun {
          status
          startedAt
          finishedAt
          durationSeconds
          error
        }
      }
      recentFailures {
        jobClass
        failedAt
        error
      }
      omdbQuota {
        used
        limit
      }
      catalog {
        movies
        series
        platforms
        ratings {
          source
          count
        }
      }
    }
  }
`;
