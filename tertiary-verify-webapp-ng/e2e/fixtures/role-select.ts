import { expect, type Locator, type Page } from '@playwright/test';

/** Interact with the same chip multiselect used by the actual role editor. */
export async function setRole(page: Page, dialog: Locator, label: string, selected: boolean) {
  const control=dialog.locator('p-multiselect');
  const toggle=control.locator('.p-multiselect-dropdown');
  await toggle.click();
  const overlay=page.locator('.p-multiselect-overlay:visible');
  await expect(overlay).toHaveCount(1);
  const option=overlay.getByRole('option',{name:label,exact:true});
  await expect(option).toHaveAttribute('aria-selected',String(!selected));
  await option.click();
  await expect(option).toHaveAttribute('aria-selected',String(selected));
  await overlay.getByRole('button',{name:'Done',exact:true}).click();
  await expect(overlay).toHaveCount(0);
  await expect(control.getByText(label,{exact:true})).toHaveCount(selected?1:0);
}
