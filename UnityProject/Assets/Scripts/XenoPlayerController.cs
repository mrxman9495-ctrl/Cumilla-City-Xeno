using UnityEngine;

[RequireComponent(typeof(CharacterController))]
public class XenoPlayerController : MonoBehaviour
{
    public float walkSpeed = 4.2f;
    public float runSpeed = 6.8f;
    public float gravity = -22f;
    public float jumpHeight = 1.25f;
    private CharacterController controller;
    private float verticalVelocity;
    private float yaw;

    private void Awake()
    {
        controller = GetComponent<CharacterController>();
        yaw = transform.eulerAngles.y;
    }

    private void Update()
    {
        float x = Input.GetAxisRaw("Horizontal");
        float z = Input.GetAxisRaw("Vertical");

        // Basic touch movement: hold the left half of the screen and drag.
        if (Input.touchCount > 0)
        {
            Touch t = Input.GetTouch(0);
            if (t.position.x < Screen.width * 0.48f)
            {
                Vector2 delta = t.deltaPosition / Mathf.Max(1f, Screen.dpi * 0.08f);
                x = Mathf.Clamp(delta.x, -1f, 1f);
                z = Mathf.Clamp(delta.y, -1f, 1f);
            }
        }

        Vector3 move = transform.right * x + transform.forward * z;
        float speed = Input.GetKey(KeyCode.LeftShift) ? runSpeed : walkSpeed;
        if (controller.isGrounded && verticalVelocity < 0) verticalVelocity = -2f;
        if (controller.isGrounded && Input.GetKeyDown(KeyCode.Space))
            verticalVelocity = Mathf.Sqrt(jumpHeight * -2f * gravity);
        verticalVelocity += gravity * Time.deltaTime;
        controller.Move((move.normalized * speed + Vector3.up * verticalVelocity) * Time.deltaTime);
    }
}
