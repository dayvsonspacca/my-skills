use laravel::testing::prelude::*;

#[laravel::test]
async fn the_health_route_responds_ok(app: Application) {
    app.get("/up").await.assert_ok();
}
