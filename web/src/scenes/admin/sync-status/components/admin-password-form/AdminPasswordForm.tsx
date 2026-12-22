import { type FormEvent, useState } from 'react';

import styles from './AdminPasswordForm.module.css';

type AdminPasswordFormProps = {
  onSubmit: (password: string) => void;
  // Shown under the field, e.g. after a wrong password.
  error?: string;
};

export function AdminPasswordForm({ onSubmit, error }: AdminPasswordFormProps) {
  const [password, setPassword] = useState('');

  function handleSubmit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (password) {
      onSubmit(password);
    }
  }

  return (
    <form
      className={styles.form}
      onSubmit={handleSubmit}
    >
      <label
        htmlFor="admin-password"
        className={styles.label}
      >
        Mot de passe d'administration
      </label>
      <input
        id="admin-password"
        type="password"
        className={styles.input}
        value={password}
        autoComplete="current-password"
        aria-invalid={Boolean(error)}
        aria-describedby={error ? 'admin-password-error' : undefined}
        onChange={(event) => setPassword(event.target.value)}
      />
      {error && (
        <p
          id="admin-password-error"
          role="alert"
          className={styles.error}
        >
          {error}
        </p>
      )}
      <button
        type="submit"
        className={styles.submit}
        disabled={!password}
      >
        Afficher l'état
      </button>
    </form>
  );
}
