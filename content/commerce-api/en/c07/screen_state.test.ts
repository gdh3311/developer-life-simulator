import { test } from 'node:test';
import assert from 'node:assert/strict';
import { screenState } from '../src/orders/screen_state.ts';

test('Just created and awaiting payment show as checking', () => {
  assert.equal(screenState('created'), 'pending');
  assert.equal(screenState('payment_pending'), 'pending');
});

test('Paid shows as placed', () => {
  assert.equal(screenState('paid'), 'confirmed');
});

test('Shipped also shows as placed', () => {
  assert.equal(screenState('shipped'), 'confirmed');
});
