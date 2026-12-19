// Zenda: local workspaces must survive an app restart.
use event_integration_test::EventIntegrationTest;
use flowy_user::entities::WorkspaceTypePB;
use flowy_user_pub::entities::WorkspaceType;

#[tokio::test]
async fn zenda_local_workspaces_survive_restart() {
  let dir = std::env::temp_dir().join(format!("zenda-ws-{}", std::process::id()));
  std::fs::create_dir_all(&dir).unwrap();
  let first_id;
  {
    let mut test =
      EventIntegrationTest::new_with_user_data_path(dir.clone(), "zenda".to_string()).await;
    test.skip_auto_remove_temp_dir();
    test.sign_up_as_anon().await;
    let all = test.get_all_workspaces().await.items;
    println!("after sign up: {:?}", all.iter().map(|w| &w.name).collect::<Vec<_>>());
    first_id = all[0].workspace_id.clone();
    let second = test.create_workspace("Ikinci alan", WorkspaceType::Local).await;
    test.open_workspace(&second.workspace_id, WorkspaceTypePB::LocalW).await;
    test.open_workspace(&first_id, WorkspaceTypePB::LocalW).await;
    tokio::time::sleep(std::time::Duration::from_secs(2)).await;
    let all = test.get_all_workspaces().await.items;
    println!("before restart: {:?}", all.iter().map(|w| &w.name).collect::<Vec<_>>());
    assert_eq!(all.len(), 2);
  }
  tokio::time::sleep(std::time::Duration::from_secs(2)).await;
  let test = EventIntegrationTest::new_with_user_data_path(dir.clone(), "zenda".to_string()).await;
  let profile = test.get_user_profile().await;
  println!("profile after restart ok: {}", profile.is_ok());
  tokio::time::sleep(std::time::Duration::from_secs(2)).await;
  let all = test.get_all_workspaces().await.items;
  println!("after restart: {:?}", all.iter().map(|w| &w.name).collect::<Vec<_>>());
  assert_eq!(all.len(), 2, "second workspace lost after restart");
  let _ = first_id;
}
