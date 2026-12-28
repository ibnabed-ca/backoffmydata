chrome.alarms.onAlarm.addListener(alarm => {
  if (alarm.name === 'clear-drop-details') chrome.storage.session.remove('profile');
});
